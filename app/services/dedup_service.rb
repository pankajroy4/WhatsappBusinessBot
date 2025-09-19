class DedupService
  TTL_SECONDS = 2.days.to_i

  def self.process_once(tenant_id, message_id)
    key = "whatsapp:#{tenant_id}:msg:#{message_id}"
    # Try to set with NX (only if not exists) + EX (expiry)
    inserted = $redis.set(key, "1", nx: true, ex: TTL_SECONDS)

    if inserted
      yield # process the message
    else
      Rails.logger.info("\n***** Duplicate message #{message_id} skipped *****")
      WHATSAPP_LOGGER.info("***** [WhatsApp #{tenant.name} - #{tenant.id}] Response: #{resp.body} *****\n")
    end
  end
end
