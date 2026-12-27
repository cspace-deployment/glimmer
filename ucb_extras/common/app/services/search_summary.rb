# frozen_string_literal: true

require "sqlite3"

# Counts a search's records by the values of one field, and lists the values of
# other fields in each group. The records are kept in a temporary SQLite file,
# so the summary can be shown and then downloaded without asking Solr again.
class SearchSummary
  EXTENSION = "db"

  # @return [String] the ID to find the summary by
  def self.create(export, summary_field, fields, files: ExportFiles.new)
    allowed = Rails.application.config.csv_output_fields
    raise ArgumentError, "unknown field" unless [ summary_field, *fields ].all? { |field| allowed.key?(field) }

    id, path = files.create(EXTENSION)
    SQLite3::Database.new(path.to_s) do |database|
      database.execute("CREATE TABLE settings (summary_field TEXT, fields TEXT)")
      database.execute("INSERT INTO settings VALUES (?, ?)", [ summary_field, fields.to_json ])
      # Columns are named by position, so no name from the request is in the SQL
      columns = [ "summary", *fields.each_index.map { |index| "field#{index}" } ]
      database.execute("CREATE TABLE records (#{columns.map { |column| "#{column} TEXT" }.join(', ')})")

      database.transaction do
        database.prepare("INSERT INTO records VALUES (#{([ '?' ] * columns.length).join(', ')})") do |insert|
          export.each_record([ summary_field, *fields ]) do |record|
            insert.execute([ text(record[summary_field], " > ").to_s, *fields.map { |field| text(record[field], " | ") } ])
          end
        end
      end
    end
    id
  end

  # @return [SearchSummary, nil] nil if there's no summary with that ID
  def self.find(id, files: ExportFiles.new)
    path = files.find(id, EXTENSION)
    new(path) if path
  end

  def self.text(value, separator)
    value.is_a?(Array) ? value.join(separator) : value&.to_s
  end
  private_class_method :text

  def initialize(path)
    @path = path
  end

  def headers
    labels = Rails.application.config.csv_output_fields
    [ "Summarizing on #{labels[summary_field]}", "Count", *fields.map { |field| labels[field] } ]
  end

  # @param limit [Integer, nil] the most rows to return, or nil for all of them
  def rows(limit: nil)
    lists = fields.each_index.map { |index| ", GROUP_CONCAT(DISTINCT field#{index})" }.join
    query("SELECT summary, COUNT(*)#{lists} FROM records GROUP BY summary ORDER BY COUNT(*) DESC, summary LIMIT ?", [ limit || -1 ])
  end

  def to_csv
    CSV.generate do |csv|
      csv << headers
      rows.each { |row| csv << row }
    end
  end

  private

  attr_reader :path

  def summary_field
    settings.first
  end

  def fields
    JSON.parse(settings.last)
  end

  def settings
    @settings ||= query("SELECT summary_field, fields FROM settings").first
  end

  def query(sql, values = [])
    SQLite3::Database.new(path.to_s, readonly: true) { |database| return database.execute(sql, values) }
  end
end
