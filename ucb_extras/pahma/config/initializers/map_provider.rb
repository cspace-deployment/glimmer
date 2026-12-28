# Be sure to restart your server when you modify this file.

# Which map "Map these search results" opens: the portal's own Leaflet map, or
# Berkeley Mapper, a separate site that downloads the results from this portal.
# Set these environment variables (e.g. with SetEnv in the Apache vhost):
#
#   MAP_PROVIDER          leaflet (the default) or berkeleymapper
#   BERKELEY_MAPPER_URL   the Berkeley Mapper to use; by default the public one
#
# A value that can't be used is logged, and the default is used instead.
module MapProvider
  LEAFLET = "leaflet"
  BERKELEY_MAPPER = "berkeleymapper"
  DEFAULT_BERKELEY_MAPPER_URL = "https://berkeleymapper.berkeley.edu"

  def self.name_from(value)
    name = value.to_s.strip.downcase
    return name if [ LEAFLET, BERKELEY_MAPPER ].include?(name)

    Rails.logger&.warn("MAP_PROVIDER #{value.inspect} isn't known: using #{LEAFLET}") unless name.empty?
    LEAFLET
  end

  def self.url_from(value)
    url = value.to_s.strip.sub(%r{/+\z}, "")
    return url if url.match?(%r{\Ahttps?://[^\s/?#]+[^\s?#]*\z}i)

    Rails.logger&.warn("BERKELEY_MAPPER_URL #{value.inspect} isn't a web address: using the public one") unless url.empty?
    DEFAULT_BERKELEY_MAPPER_URL
  end

  def self.berkeley_mapper?
    Rails.configuration.x.map_provider == BERKELEY_MAPPER
  end
end

Rails.application.config.x.map_provider = MapProvider.name_from(ENV["MAP_PROVIDER"])
Rails.application.config.x.berkeley_mapper_url = MapProvider.url_from(ENV["BERKELEY_MAPPER_URL"])
