# =================== app/services/webhook_processor_service.rb ====================
class Whatsapp::WebhookProcessorService
  class InvalidPayloadError < StandardError; end

  def self.call(body)
    raise InvalidPayloadError unless body["entry"]

    body["entry"].each do |entry|
      tenant = Tenant.find_by(waba_id: entry["id"])
      unless tenant
        Rails.logger.warn("Tenant not found for waba_id=#{entry["id"]}")
        next
      end

      Array(entry["changes"]).each do |change|
        Array(change.dig("value", "messages")).each do |message|
          Whatsapp::MessageDispatcherService.call(tenant, message)
        end
      end
    end
  end
end
