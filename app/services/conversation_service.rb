# app/services/conversation_service.rb
class ConversationService
  def self.start_menu(tenant, from)
    session = Session.find_or_initialize_by(tenant: tenant, phone: from)
    session.update!(state: "menu")

    sections = [
      {
        title: "Actions",
        rows: [
          { id: "change_order", title: "Change order quantity", description: "Modify an existing order" },
          { id: "request_leave", title: "Request leave", description: "File a leave request" },
        ],
      },
    ]

    WhatsappService.send_list(tenant, from, header: "Welcome", body: "Choose an option", button_text: "Select", sections: sections)
  end

  def self.handle_interactive_reply(tenant, from, id)
    session = Session.find_or_initialize_by(tenant: tenant, phone: from)

    case id
    when "change_order"
      session.update!(state: "change_order_wait")
      WhatsappService.send_text(tenant, from, "Please send your Order ID and new quantity in format: ORDER123, 5")
    when "request_leave"
      session.update!(state: "request_leave_wait")
      WhatsappService.send_text(tenant, from, "Please send leave dates in format: 2025-10-01 to 2025-10-03")
    else
      WhatsappService.send_text(tenant, from, "I didn't understand that choice. Reply 'menu' to see options.")
    end
  end

  def self.handle_user_text(tenant, from, text)
    session = Session.find_or_initialize_by(tenant: tenant, phone: from)

    if session.state.nil? || session.state == "menu"
      return start_menu(tenant, from)
    end

    case session.state
    when "change_order_wait"
      order_id, qty = text.split(",").map(&:strip)
      # TODO: call Orders API for tenant
      session.update!(state: "idle")
      WhatsappService.send_text(tenant, from, "Order #{order_id} updated with quantity #{qty}.")
    when "request_leave_wait"
      # TODO: parse dates and call HR API
      session.update!(state: "idle")
      WhatsappService.send_text(tenant, from, "Leave request received: #{text}")
    else
      WhatsappService.send_text(tenant, from, "Sorry, I couldn't process that. Reply 'menu' to start.")
    end
  end
end
