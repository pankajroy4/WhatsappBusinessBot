# =========================== app/services/conversation_service.rb ========================
class Whatsapp::ConversationService
  BUTTON_ROUTES = {
    "CANCEL_ORDER" => :handle_cancel_order,
    "REQUEST_LEAVE" => :handle_request_leave,
    "VIEW_CATALOG" => :handle_view_catalog,
    "CONFIRM_CANCEL_ORDER" => :handle_cancel_order_confirm,
    "QUIT_CANCEL_ORDER" => :handle_cancel_order_quit,
    "MORE_ACTION" => :handle_more_action,
  }.freeze

  DYNAMIC_ROUTES = {
    /^CONFIRM_ORDER_([A-Za-z0-9-]+)$/ => :handle_confirm_order,
    /^CANCEL_ORDER_([A-Za-z0-9-]+)$/ => :handle_cancel_order,
  }.freeze

  def self.start_menu(tenant, from)
    session = Session.find_or_create_by!(tenant: tenant, phone: from)
    session.show_menu! unless session.menu?
    Whatsapp::WhatsappService.send_interactive_greeting_menu(tenant, from)
  end

  def self.handle_interactive_reply(tenant, from, id)
    session = Session.find_or_create_by!(tenant: tenant, phone: from)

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
    session = Session.find_or_create_by!(tenant: tenant, phone: from)
    text = text.to_s.strip

    case session.state
    when "idle", "menu"
      return start_menu(tenant, from)
    when "request_leave"
      # TODO: parse dates and call HR API
      session.reset!
      Whatsapp::WhatsappService.send_text(tenant, from, "Leave request received: #{text}")
    when "shift_selection"
      handle_shift_selection(session, tenant, from, text)
    when "cancel_order"
      # we come here, when user reply with start date and end date to cancel the order.
      # now ask for shift
      cancel_order_dates = text.split(",").map(&:strip)
      handle_cancel_order_date_selection(tenant, from, cancel_order_dates)
    when "cancel_order_shift_selection"
      # at this point we will have, all dates and shift. Now we will ask for product to cancel. so we will send product list.
      handle_cancel_order_shift_selection(tenant, from, text)
    when "cancel_order_product_selection"
      # at this point we will have, all dates and shift and products. Now we will show the selected product, dates and shift to user and ask for confirmation.
      product_ids = text.split(",").map(&:strip).map(&:to_i)
      handle_cancel_order_product_selection(tenant, from, product_ids)
    else
      session.reset!
      Whatsapp::WhatsappService.send_text(tenant, from, "Sorry, I couldn't process that. Reply 'menu' to start.")
    end
  end

  def self.handle_cancel_order_date_selection(tenant, from, cancel_order_dates)
    session = Session.find_or_create_by!(tenant: tenant, phone: from)
    session.select_cancel_order_shift!
    # session.update!(data: { dates: cancel_order_dates }.to_json)
    session.data["dates"] = cancel_order_dates
    session.save!

    text = "Please choose shift:"
    Whatsapp::WhatsappService.send_shift_selection(tenant, from, text)
  end

  def self.handle_cancel_order_shift_selection(tenant, from, shift)
    session = Session.find_or_create_by!(tenant: tenant, phone: from)
    session.select_cancel_order_product!
    session.data["shift"] = shift
    session.save!

    products = [
      { "id" => "fdhs437hsd", "name" => "Red Shoes", "price" => 1499 },
      { "id" => "pmf9423hr", "name" => "Blue Jeans", "price" => 2299 },
      { "id" => "vnd392hfa", "name" => "Leather Belt", "price" => 799 }
    ]

    #Note as of now we will simple show some products , later it wiil be fetched from database
    Whatsapp::WhatsappService.send_cancel_order_product_selection(tenant, from, products)
  end

  def self.handle_cancel_order_product_selection(tenant, from, product_ids)
    session = Session.find_or_create_by!(tenant: tenant, phone: from)
    session.select_cancel_order_confirmation!
    # session.update!(data: { selected_product_ids: product_ids }.to_json)
    Whatsapp::WhatsappService.send_interactive_cancel_order_confirmation(tenant, from, product_ids)
  end

  def self.handle_order(tenant, from, order_data, product_items)
    session = Session.find_or_create_by!(tenant: tenant, phone: from)
    session.select_shift!
    session.update!(data: { order_data: order_data, product_items: product_items }.to_json)

    price = product_items.sum { |item| item["quantity"].to_i * item["item_price"].to_f }
    text = "Your order total is ₹#{price.round(2)}. Please choose your delivery shift:"
    Whatsapp::WhatsappService.send_shift_selection(tenant, from, text)
  end

  private

  def self.handle_more_action(session, tenant, from)
    Whatsapp::WhatsappService.send_interactive_more_menu(tenant, from)
  end

  def self.handle_cancel_order(session, tenant, from)
    session.request_cancel_order!
    message = <<~MSG
      Please enter the date(s) for which you want to cancel the order.

      • For a *single date*: `yyyy-mm-dd`  
        Example: `2025-12-12`

      • For a *date range*: `yyyy-mm-dd to yyyy-mm-dd`  
        Example: `2025-12-22 to 2025-12-28`
    MSG

    Whatsapp::WhatsappService.send_text(tenant, from, message.strip)
  end

  def self.handle_request_leave(session, tenant, from)
    session.request_leave!
    Whatsapp::WhatsappService.send_text(tenant, from, "Please send leave dates in format: yyyy-mm-dd to yyyy-mm-dd")
  end

  def self.handle_view_catalog(_session, tenant, from)
    Whatsapp::WhatsappService.send_catlog(tenant, from)
  end

  def self.handle_confirm_order(order_id, tenant, from)
    session = Session.find_by(tenant: tenant, phone: from)
    if session&.data
      data = session.data
      shift = data["shift"]

      # TODO: Persist order to DB
      session.reset!
      Whatsapp::WhatsappService.send_order_confirmed(tenant, from, order_id, shift)
    else
      Whatsapp::WhatsappService.send_text(tenant, from, "Order ##{order_id} not found.")
    end
  end

  # handle_cancel_order
  def self.handle_cancel_order_booking(order_id, tenant, from)
    if order_id
      # TODO: Update order status
      session.reset!
      Whatsapp::WhatsappService.send_order_cancelled(tenant, from, order_id)
    else
      Whatsapp::WhatsappService.send_text(tenant, from, "Order ##{order_id} not found.")
    end
  end

  def self.handle_cancel_order_confirm(session, tenant, from)
    session.reset!
    session.data["confrimed"] = "yes confimred"
    session.save
    Whatsapp::WhatsappService.send_cancel_order_confirmed(tenant, from)
  end

  def self.handle_cancel_order_quit(session, tenant, from)
    session.reset!
    session.data["quit"] = "yes quited"
    session.save
    Whatsapp::WhatsappService.send_cancel_order_quit(tenant, from)
  end

  def self.handle_unknown_choice(tenant, from)
    Whatsapp::WhatsappService.send_text(tenant, from, "I didn't understand that choice. Reply 'menu' to see options.")
  end

  def self.handle_shift_selection(session, tenant, from, text)
    if %w[morning evening].include?(text.downcase)
      data = JSON.parse(session.data)
      order_data = data["order_data"]
      product_items = data["product_items"]
      shift = text.downcase

      session.confirm_order!
      session.update!(data: { order_data: order_data, product_items: product_items, shift: shift }.to_json)

      total = product_items.sum { |item| item["quantity"].to_i * item["item_price"].to_f }
      Whatsapp::WhatsappService.send_interactive_order_confirmation(tenant, from, total, shift)
    else
      Whatsapp::WhatsappService.send_text(tenant, from, "Please reply with 'morning' or 'evening' for your delivery shift.")
    end
  end
end
