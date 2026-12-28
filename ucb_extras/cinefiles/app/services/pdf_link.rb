# frozen_string_literal: true

# The image server's address for a Cinefiles PDF, signed for a signed-in reader (HMP-537).
#
# The signature lets Serena, the new image server, check that the portal vouches for the reader. The rules are Serena's
# (ets-berkeley-edu/cspace-media-server, docs/design.md, Signed links). The legacy imageserver ignores it.
#
# The key is in the portal's encrypted credentials:
#
#   pdf_link_signing:
#     kid: <the key's ID>
#     key: <the key, at least 32 characters>
#
# Without a usable key the link isn't signed, and Serena refuses restricted PDFs.
module PdfLink
  TENANT = 'cinefiles'
  LIFETIME = 15.minutes
  MIN_KEY_LENGTH = 32 # Serena ignores shorter keys

  def self.url(csid, view:, user:)
    url = "#{Rails.configuration.x.imageserver_url}/blobs/#{csid}/content/#{view}_pdf:"
    kid, key = signing_key
    return url if key.nil?

    exp = LIFETIME.from_now.to_i
    "#{url}?#{{ exp: exp, uid: user.id, kid: kid, sig: signature(key, csid, exp, user.id) }.to_query}"
  end

  def self.signature(key, csid, exp, uid)
    text = [ 'v1', TENANT, csid, exp, uid ].join("\n")
    Base64.urlsafe_encode64(OpenSSL::HMAC.digest('SHA256', key, text), padding: false)
  end

  def self.signing_key
    settings = Rails.application.credentials.pdf_link_signing
    return if settings.nil?

    kid, key = settings.values_at(:kid, :key).map(&:to_s)
    return [ kid, key ] if kid.match?(/\A[A-Za-z0-9._-]{1,64}\z/) && key.length >= MIN_KEY_LENGTH

    Rails.logger.error('pdf_link_signing in the credentials is not usable: PDF links are not signed')
    nil
  end
  private_class_method :signing_key
end
