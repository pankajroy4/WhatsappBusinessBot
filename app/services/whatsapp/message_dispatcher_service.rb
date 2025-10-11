# ================ app/services/message_dispatcher_service.rb ==========================
class Whatsapp::MessageDispatcherService
  def self.call(tenant, message)
    msg_id = message["id"]
    from = message["from"]

    # Check if this customer is registered under the tenant
    # customer = Customer.find_by(tenant: tenant, phone: from)
    # unless customer
    #   Rails.logger.warn("Unregistered customer #{from} tried to message tenant #{tenant.id}")
    #   WhatsappService.send_text( tenant, from, "Sorry, your number is not registered with #{tenant.name}. Please contact support.")
    #   return
    # end

    Whatsapp::DedupService.process_once(tenant.id, msg_id) do
      case message["type"]
      when "interactive"
        handle_interactive(tenant, from, message["interactive"])
      when "button"
        Whatsapp::ConversationService.handle_interactive_reply(tenant, from, message.dig("button", "payload"))
      when "text"
        handle_text(tenant, from, message.dig("text", "body"))
      when "order"
        handle_interactive_order(tenant, message)
      end
    end
  end

  def self.handle_interactive(tenant, from, interactive)
    case interactive["type"]
    when "button_reply"
      case interactive["button_reply"]["id"]
      when "SHIFT_MORNING"
        Whatsapp::ConversationService.handle_user_text(tenant, from, "morning")
      when "SHIFT_EVENING"
        Whatsapp::ConversationService.handle_user_text(tenant, from, "evening")
      when "SHIFT_BOTH"
        Whatsapp::ConversationService.handle_user_text(tenant, from, "both")
      else
        Whatsapp::ConversationService.handle_interactive_reply(tenant, from, interactive["button_reply"]["id"])
      end
    when "list_reply"
      Whatsapp::ConversationService.handle_interactive_reply(tenant, from, interactive["list_reply"]["id"])
    end
  end

  def self.handle_text(tenant, from, text)
    text = text.to_s.strip
    if text.downcase == "menu"
      Whatsapp::ConversationService.start_menu(tenant, from)
    else
      Whatsapp::ConversationService.handle_user_text(tenant, from, text)
    end
  end

  def self.handle_interactive_order(tenant, message)
    from = message["from"]
    order_data = message["order"]
    product_items = order_data["product_items"]

    Whatsapp::ConversationService.handle_order(tenant, from, order_data, product_items)
  end
end
