class Whatsapp::SignatureVerifierService
  def self.call(raw_body, signature)
    return false unless signature

    expected = "sha256=" + OpenSSL::HMAC.hexdigest(
      "sha256",
      Rails.application.credentials.dig(:whatsapp, :app_secret),
      raw_body
    )

    Rack::Utils.secure_compare(expected, signature)
  end
end
