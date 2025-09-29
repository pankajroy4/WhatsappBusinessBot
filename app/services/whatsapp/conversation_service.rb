# =========================== app/services/conversation_service.rb ========================
class Whatsapp::ConversationService
  BUTTON_ROUTES = {
    "CHANGE_ORDER" => :handle_change_order,
    "REQUEST_LEAVE" => :handle_request_leave,
    "VIEW_CATALOG" => :handle_view_catalog,
  }.freeze

  DYNAMIC_ROUTES = {
    /^CONFIRM_ORDER_([A-Za-z0-9-]+)$/ => :handle_confirm_order,
    /^CANCEL_ORDER_([A-Za-z0-9-]+)$/ => :handle_cancel_order,
  }.freeze

  def self.start_menu(tenant, from)
    session = Session.find_or_initialize_by(tenant: tenant, phone: from)
    session.update!(state: "menu")

    Whatsapp::WhatsappService.send_interactive_greeting_menu(tenant, from)
  end

  def self.handle_interactive_reply(tenant, from, id)
    session = Session.find_or_initialize_by(tenant: tenant, phone: from)

    if BUTTON_ROUTES.key?(id)
      send(BUTTON_ROUTES[id], session, tenant, from)
    else
      matched = DYNAMIC_ROUTES.find { |regex, _| id.match?(regex) }
      if matched
        regex, method = matched
        order_id = id.match(regex)[1]
        send(method, order_id, tenant, from)
      else
        handle_unknown_choice(tenant, from)
      end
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
      Whatsapp::WhatsappService.send_text(tenant, from, "Order #{order_id} updated with quantity #{qty}.")
    when "request_leave_wait"
      # TODO: parse dates and call HR API
      session.update!(state: "idle")
      Whatsapp::WhatsappService.send_text(tenant, from, "Leave request received: #{text}")
    when "shift_selection"
      if %w[morning evening].include?(text.downcase)
        order_data = JSON.parse(session.data)["order_data"]
        product_items = JSON.parse(session.data)["product_items"]
        shift = text.downcase

        # Save shift info temporarily in session
        session.update!(state: "confirm_order", data: { order_data: order_data, product_items: product_items, shift: shift }.to_json)

        total = product_items.sum { |item| item["quantity"].to_i * item["item_price"].to_f }
        Whatsapp::WhatsappService.send_interactive_order_confirmation(tenant, from, total, shift)
      else
        Whatsapp::WhatsappService.send_text(tenant, from, "Please reply with 'morning' or 'evening' for your delivery shift.")
      end
    else
      Whatsapp::WhatsappService.send_text(tenant, from, "Sorry, I couldn't process that. Reply 'menu' to start.")
    end
  end

  def self.handle_order(tenant, from, order_data, product_items)
    session = Session.find_or_initialize_by(tenant: tenant, phone: from)
    session.update!(state: "shift_selection", data: { order_data: order_data, product_items: product_items }.to_json)

    price = product_items.sum { |item| item["quantity"].to_i * item["item_price"].to_f }
    Whatsapp::WhatsappService.send_shift_selection(tenant, from, price.round(2))
  end

  private

  def self.handle_change_order(session, tenant, from)
    session.update!(state: "change_order_wait")
    Whatsapp::WhatsappService.send_text(tenant, from, "Please send your Order ID and new quantity in format: ORDER123, 5")
  end

  def self.handle_request_leave(session, tenant, from)
    session.update!(state: "request_leave_wait")
    Whatsapp::WhatsappService.send_text(tenant, from, "Please send leave dates in format: yyyy-mm-dd to yyyy-mm-dd")
  end

  def self.handle_view_catalog(_session, tenant, from)
    Whatsapp::WhatsappService.send_catlog(tenant, from)
  end

  def self.handle_confirm_order(order_id, tenant, from)
    session = Session.find_by(tenant: tenant, phone: from)
    if session&.data
      data = JSON.parse(session.data)
      shift = data["shift"]

      # Persist order here:
      # order = Order.create!(tenant: tenant, phone: from, shift: shift, ...)

      session.update!(state: "idle", data: nil)
      Whatsapp::WhatsappService.send_order_confirmed(tenant, from, order_id, shift)
    else
      Whatsapp::WhatsappService.send_text(tenant, from, "Order ##{order_id} not found.")
    end
  end

  def self.handle_cancel_order(order_id, tenant, from)
    # order = Order.find_by(id: order_id)
    if order_id
      # order.update!(status: "cancelled")
      Whatsapp::WhatsappService.send_order_cancelled(tenant, from, order_id)
    else
      Whatsapp::WhatsappService.send_text(tenant, from, "Order ##{order_id} not found.")
    end
  end

  def self.handle_unknown_choice(tenant, from)
    Whatsapp::WhatsappService.send_text(tenant, from, "I didn't understand that choice. Reply 'menu' to see options.")
  end
end
