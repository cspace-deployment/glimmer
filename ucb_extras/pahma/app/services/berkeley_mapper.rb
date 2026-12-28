# frozen_string_literal: true

require "csv"

# Hands a search over to Berkeley Mapper, which is opened with the addresses of
# two files and downloads them itself: the records, and how to show them. The
# portal makes both when asked for them, so there are no files to store or delete.
#
# The records' address holds the search, signed so that it can't be changed, and
# stops working after LINK_LIFETIME. Berkeley Mapper downloads the file each time
# its page is loaded, so reloading an older map fails.
class BerkeleyMapper
  LINK_LIFETIME = 1.hour

  # Column => the type Berkeley Mapper knows it by. It finds the coordinates by
  # their types; the others only have to differ from each other.
  COLUMNS = {
    "Museum number" => "char120:1",
    "Object name" => "char120:2",
    "Collection place" => "char255:1",
    "Culture hierarchy" => "char255:2",
    "Record ID" => "char120:3",
    "Latitude" => "darwin:decimallatitude",
    "Longitude" => "darwin:decimallongitude"
  }.freeze
  HIDDEN = [ "Record ID", "Latitude", "Longitude" ].freeze
  # The first is used until the visitor picks another: whole hierarchies make a long legend
  COLOR_BY = [ "Object name", "Culture hierarchy" ].freeze

  class << self
    # @return [String] the address that opens Berkeley Mapper with these two files
    def map_url(records_url:, settings_url:)
      query = { tabfile: records_url, configfile: settings_url }.to_query
      "#{Rails.configuration.x.berkeley_mapper_url}/index.html?#{query}"
    end

    def sign(search_params)
      verifier.generate(search_params, expires_in: LINK_LIFETIME)
    end

    # @return [Hash, nil] the search, or nil if the link was altered or has expired
    def verify(token)
      verifier.verified(token.to_s)
    end

    # @param items [Array<Hash>] from MapSearch
    def records_file(items)
      CSV.generate(col_sep: "\t") do |file|
        file << COLUMNS.keys
        items.each { |item| file << COLUMNS.keys.map { |column| item[column].to_s.squish } }
      end
    end

    private

    def verifier
      @verifier ||= ActiveSupport::MessageVerifier.new(
        Rails.application.key_generator.generate_key("berkeley_mapper"), url_safe: true, serializer: JSON
      )
    end
  end
end
