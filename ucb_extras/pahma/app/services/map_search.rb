# frozen_string_literal: true

# Finds the records to draw on the "Map these search results" page.
#
# Runs the same search as the results page, but asks Solr once, for only the
# fields the map shows and only records that have a location. Without those
# limits, each map would pull every field of every matching record out of Solr.
class MapSearch
  MAX_RECORDS = 2000
  LOCATION_FIELD = "objfcpgeoloc_p"
  FIELDS = {
    "id" => "Record ID",
    "objmusno_s" => "Museum number",
    "objname_s" => "Object name",
    "objfcp_s" => "Collection place",
    "objculturetree_ss" => "Culture hierarchy",
    LOCATION_FIELD => "Lat/long"
  }.freeze

  # @param search_params [Hash] the results page's parameters (q, f, range...)
  def initialize(search_params, blacklight_config: CatalogController.blacklight_config)
    @search_params = search_params
    @blacklight_config = blacklight_config
  end

  # @return [Array<Hash>] one hash for each record that can be mapped
  def items
    documents = blacklight_config.repository.search(params: solr_params).documents
    documents.filter_map { |document| item(document) }
  end

  # @return [Boolean] whether any record has a location, without fetching them
  def any?
    blacklight_config.repository.search(params: solr_params.merge(rows: 0)).total.positive?
  end

  def solr_params
    state = Blacklight::SearchState.new(search_params, blacklight_config)
    service = Blacklight::SearchService.new(config: blacklight_config, search_state: state)
    request = service.search_builder.with(state).to_hash.deep_dup

    # The map doesn't use the facet counts and statistics of the results page.
    request.delete_if { |name, _| name.to_s.match?(/\A(facet|stats|f)(\.|\z)/) }
    request.append_filter_query("#{LOCATION_FIELD}:[* TO *]")
    request.merge(facet: false, fl: FIELDS.keys.join(","), start: 0, rows: MAX_RECORDS)
  end

  private

  attr_reader :search_params, :blacklight_config

  def item(document)
    latitude, longitude = document[LOCATION_FIELD].to_s.split(",").map { |part| Float(part, exception: false) }
    return if latitude.nil? || longitude.nil?

    {
      "Latitude" => latitude,
      "Longitude" => longitude,
      "Record ID" => document.id,
      "Museum number" => document["objmusno_s"],
      "Object name" => document["objname_s"],
      "Collection place" => document["objfcp_s"],
      "Culture hierarchy" => Array(document["objculturetree_ss"]).join(" / ").presence
    }
  end
end
