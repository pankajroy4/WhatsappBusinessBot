class Whatsapp::SignatureVerifierService
  def self.call(payload, signature_header)
    return false if signature_header.blank? || payload.blank?

    begin
      scheme, signature = signature_header.split("=", 2)
      return false unless scheme == "sha256" && signature.present?

      secret = Rails.application.credentials.dig(:whatsapp, :app_secret)
      return false if secret.blank?

      digest = OpenSSL::HMAC.hexdigest("sha256", secret, payload)

      # constant-time comparison
      ActiveSupport::SecurityUtils.secure_compare(digest, signature)
    rescue => e
      WHATSAPP_LOGGER.error("[SignatureVerifierService] Error: #{e.class} - #{e.message}")
      false
    end
  end
end
