# Be sure to restart your server when you modify this file.

# Makes the portal take its hostname only from the Host header, which Apache has
# already matched to this portal. Rails would otherwise prefer X-Forwarded-Host,
# which any client can send, and use it in the addresses it writes into pages.
# Nothing in front of the portals sends these headers. If a proxy that needs them
# is ever added, it must overwrite whatever the client sent.
class RequestHostname
  IGNORED_HEADERS = %w[HTTP_X_FORWARDED_HOST HTTP_FORWARDED].freeze

  def initialize(app)
    @app = app
  end

  def call(env)
    IGNORED_HEADERS.each { |header| env.delete(header) }
    @app.call(env)
  end
end

Rails.application.config.middleware.insert_before 0, RequestHostname
