# frozen_string_literal: true

# Reads every record that matches a results page's search, for the CSV and
# summary downloads. Runs the same search as the results page, a page at a time.
class SearchExport
  PAGE_SIZE = 10_000

  # @param search_params [Hash] the results page's parameters (q, f, range...)
  def initialize(search_params, blacklight_config: CatalogController.blacklight_config)
    @search_params = search_params
    @blacklight_config = blacklight_config
  end

  # @param fields [Array<String>] the Solr fields to read
  # @yieldparam record [Hash] one record's values
  def each_record(fields)
    request = solr_params(fields)
    cursor = "*"
    loop do
      response = blacklight_config.repository.search(params: request.merge(cursorMark: cursor))
      response["response"]["docs"].each { |record| yield record }
      next_cursor = response["nextCursorMark"]
      break if next_cursor.nil? || next_cursor == cursor

      cursor = next_cursor
    end
  end

  def solr_params(fields)
    state = Blacklight::SearchState.new(search_params, blacklight_config)
    service = Blacklight::SearchService.new(config: blacklight_config, search_state: state)
    request = service.search_builder.with(state).to_hash.deep_dup

    # Downloads don't use the facet counts and statistics of the results page.
    request.delete_if { |name, _| name.to_s.match?(/\A(facet|stats|f)(\.|\z)/) }
    # Solr's cursor needs a sort that ends with the unique key.
    request.merge(facet: false, fl: [ "id", *fields ].uniq.join(","), start: 0, rows: PAGE_SIZE, sort: "score desc, id asc")
  end

  # @return [String] the search in words, one line for each part of it
  def description
    lines = []
    search_params.each do |name, value|
      case name
      when "q" then lines << line(search_params["search_field"], value)
      when "f", "f_inclusive", "range" then each_pair(value) { |field, part| lines << line(field, part) }
      when "clause" then each_pair(value) { |_, part| lines << line(part["field"], part["query"]) if part.is_a?(Hash) }
      else lines << line(name, value) if blacklight_config.search_fields.key?(name)
      end
    end
    lines.compact.join("\n")
  end

  private

  attr_reader :search_params, :blacklight_config

  def each_pair(value, &block)
    value.each_pair(&block) if value.is_a?(Hash)
  end

  def line(field, value)
    value = "#{value['begin']} to #{value['end']}" if value.is_a?(Hash)
    value = Array(value).join(", ")
    "#{label(field)} : #{value}" if value.present?
  end

  def label(field)
    Rails.application.config.csv_output_fields[field] ||
      blacklight_config.search_fields[field]&.label ||
      blacklight_config.facet_fields[field]&.label ||
      field.presence || "Search"
  end
end
