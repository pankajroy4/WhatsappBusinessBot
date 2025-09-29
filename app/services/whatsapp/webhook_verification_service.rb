class Whatsapp::WebhookVerificationService
  def self.call(params)
    mode = params["hub.mode"]
    token = params["hub.verify_token"]

    tenant = Tenant.find_by(webhook_verify_token: token)
    tenant.present? && mode == "subscribe"
  end
end
