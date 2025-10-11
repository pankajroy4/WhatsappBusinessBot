class MessageDispatchJob < ApplicationJob
  def perform(tenant_id, message)
    tenant = Tenant.find_by(id: tenant_id)
    begin
      unless tenant
        WHATSAPP_LOGGER.warn("[MessageDispatchJob] Tenant id=#{tenant_id} not found")
        return
      end

      Whatsapp::MessageDispatcherService.call(tenant, message)
    rescue => e
      from = message["from"]
      session = Session.find_or_create_by!(tenant: tenant, phone: from)
      session&.reset!
      WHATSAPP_LOGGER.error("[MessageDispatchJob] Error: #{e.class} - #{e.message} - #{e.backtrace}")
      Whatsapp::WhatsappService.send_text(tenant, from, "Sorry, I couldn't process that. Reply 'menu' to start.")
    end
  end
end
