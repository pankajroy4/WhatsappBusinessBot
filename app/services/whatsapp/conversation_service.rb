# =========================== app/services/conversation_service.rb ========================
class Whatsapp::ConversationService
  BUTTON_ROUTES = {
    "VIEW_CATALOG" => :handle_view_catalog,
    "MORE_ACTION" => :handle_more_action,

    "REQUEST_LEAVE" => :handle_leave_request,

    "CANCEL_ORDER" => :handle_cancel_order_request,
    "CONFIRM_CANCEL_ORDER" => :handle_cancel_order_confirm,
    "QUIT_CANCEL_ORDER" => :handle_cancel_order_quit,

    "ORDER_BOOKING" => :handle_order_booking_request,
    "CONFIRM_ORDER_BOOKING" => :handle_order_booking_confirmation,
    "CANCEL_ORDER_BOOKING" => :handle_order_booking_cancellation,

    "CHANGE_ORDER" => :handle_order_change_request,
    "CONFIRM_ORDER_CHANGE" => :handle_order_change_confirmation,
    "CANCEL_ORDER_CHANGE" => :handle_order_change_cancellation,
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
      handle_unknown_choice(tenant, from)
    end
  end

  def self.handle_user_text(tenant, from, text)
    session = Session.find_or_create_by!(tenant: tenant, phone: from)
    text = text.to_s.strip

    case session.state
    when "idle", "menu"
      return start_menu(tenant, from)
    when "leave_request"
      # We come here when user reply with dates of leaves.
      # TODO: parse dates and mark leaves in database by calling service.
      # TODO: If user has sended valid dates then we reply with success messages, other wise we will reply with errors.
      session.reset! # DO reset only when laves marked successfully.
      Whatsapp::WhatsappService.send_text(tenant, from, "Leave request received for: #{text}")

    #====================== Cancel Order ===================

    when "cancel_order_request"
      # we come here, when user reply with start date and end date to cancel the order. Now ask for shift
      handle_cancel_order_date_selection(tenant, from, text)
    when "cancel_order_date_selected"
      # we come here, when user reply with shift
      handle_cancel_order_shift_selection(tenant, from, text)
    when "cancel_order_shift_selected"
      # we came here when usr replied with producst indices
      product_ids = text.split(",").map(&:strip).map(&:to_i)
      handle_cancel_order_product_selection(tenant, from, product_ids)

    #====================== Order Booking ===================

    when "order_booking_request"
      # Here we will get the index of products selected by user to make order booking.
       product_ids = text.split(",").map(&:strip).map(&:to_i)
      handle_order_booking_product_selection(session, tenant, from, product_ids)
    when "order_booking_product_selected"
      # We came here when user reply with quantity.We already have index and products ids in session stored.
      quantities = text.split(",").map(&:strip).map(&:to_f)
      handle_order_booking_quantity_selection(session, tenant, from, quantities)
    when "order_booking_quantity_selected"
      # We came here when user reply with dates.We already have index and products ids and quantity in session stored.
      handle_order_booking_date_selection(session, tenant, from, text)
    when "order_booking_date_selected"
      # We came here when user reply with shifts. Now we have everything, Now asks for confirmations
      handle_order_booking_shift_selection(session, tenant, from, text)
    
    #====================== Order Change ===================

    when "order_change_request"
      # we come here, when user reply with dates of order change. Now ask for shift
      handle_order_change_date_selection(session, tenant, from, text)
    when "order_change_date_selected"
      # we come here, when user reply with shift of order change
      handle_order_change_shift_selection(session, tenant, from, text)
    when "order_change_shift_selected"
      # we come here, when user reply with product index of order change
      product_ids = text.split(",").map(&:strip).map(&:to_i)
      handle_order_change_product_selection(session, tenant, from, product_ids)
    when "order_change_product_selected"
      # we come here, when user reply with quantity of order change
      quantities = text.split(",").map(&:strip).map(&:to_f)
      handle_order_change_quantity_selection(session, tenant, from, quantities)
    else
      session.reset!
      Whatsapp::WhatsappService.send_text(tenant, from, "Sorry, I couldn't process that. Reply 'menu' to start.")
    end
  end

  private

  def self.handle_more_action(session, tenant, from)
    Whatsapp::WhatsappService.send_interactive_more_menu(tenant, from)
  end

  def self.handle_view_catalog(_session, tenant, from)
    Whatsapp::WhatsappService.send_catlog(tenant, from)
  end

  def self.handle_leave_request(session, tenant, from)
    session.leave_request!
    message = <<~MSG
      Please enter the date(s) for which you want *leave*.

      • For a *single date*: `yyyy-mm-dd`  
        Example: `2025-12-12`

      • For a *date range*: `yyyy-mm-dd to yyyy-mm-dd`  
        Example: `2025-12-22 to 2025-12-28`
    MSG
    Whatsapp::WhatsappService.send_text(tenant, from, message.strip)
  end


  # =================== Cancel Order methods handlers ==========================

  def self.handle_cancel_order_request(session, tenant, from)
    session.cancel_order_request!
    message = <<~MSG
      Please enter the date(s) for which you want to cancel the order.

      • For a *single date*: `yyyy-mm-dd`  
        Example: `2025-12-12`

      • For a *date range*: `yyyy-mm-dd to yyyy-mm-dd`  
        Example: `2025-12-22 to 2025-12-28`
    MSG

    Whatsapp::WhatsappService.send_text(tenant, from, message.strip)
  end

  def self.handle_cancel_order_date_selection(tenant, from, cancel_order_dates)
    session = Session.find_or_create_by!(tenant: tenant, phone: from)
    session.cancel_order_date_selected!
    session.data["dates"] = cancel_order_dates
    session.save!

    text = "Please choose shift:"
    Whatsapp::WhatsappService.send_shift_selection(tenant, from, text)
  end

  def self.handle_cancel_order_shift_selection(tenant, from, shift)
    session = Session.find_or_create_by!(tenant: tenant, phone: from)
    session.cancel_order_shift_selected!
    session.data["shift"] = shift
    session.save!

    #Note as of now we will simple show some products , later it wiil be fetched from database
    Whatsapp::WhatsappService.send_cancel_order_product_selection(tenant, from)
  end

  def self.handle_cancel_order_product_selection(tenant, from, product_ids)
    session = Session.find_or_create_by!(tenant: tenant, phone: from)
    session.cancel_order_product_selected!
    Whatsapp::WhatsappService.send_interactive_cancel_order_confirmation(tenant, from, product_ids)
  end

  def self.handle_cancel_order_confirm(session, tenant, from)
    session.cancel_order_confirmed!
    session.data["cancel_order"] = "confimred"
    session.save
    session.reset!
    Whatsapp::WhatsappService.send_cancel_order_confirmed(tenant, from)
  end

  def self.handle_cancel_order_quit(session, tenant, from)
    session.cancel_order_quited!
    session.data["cancel_order"] = "quited"
    session.save
    session.reset!
    Whatsapp::WhatsappService.send_cancel_order_quit(tenant, from)
  end

  def self.handle_unknown_choice(tenant, from)
    Whatsapp::WhatsappService.send_text(tenant, from, "I didn't understand that choice. Reply 'menu' to see options.")
  end

  # ================= Order Booking methods handlers =============================

  def self.handle_order_booking_request(session, tenant, from)
    session.order_booking_request!
    Whatsapp::WhatsappService.send_order_booking_products(tenant, from)
  end

  def self.handle_order_booking_product_selection(session, tenant, from, product_ids)
    session.order_booking_product_selected!
    Whatsapp::WhatsappService.send_order_booking_product_quantity_selection(tenant, from, product_ids)
  end

  def self.handle_order_booking_quantity_selection(session, tenant, from, quantities)
    return unless session && session.data.present?
    session.order_booking_quantity_selected!

    data = session.data || {}
    product_mapping = data["selected_product_for_order_booking"] || []
    product_mapping.each_with_index do |prod, index|
      prod["qty"] = quantities[index] || 1.0 #if user do not give the quantity for a selected product then it will 1 bydefault.
    end
    session.save

    message = <<~MSG
      Please enter the date(s) for which you want order booking.

      • For a *single date*: `yyyy-mm-dd`  
        Example: `2025-12-12`

      • For a *date range*: `yyyy-mm-dd to yyyy-mm-dd`  
        Example: `2025-12-22 to 2025-12-28`
    MSG

    Whatsapp::WhatsappService.send_text(tenant, from, message.strip)
  end

  def self.handle_order_booking_date_selection(session, tenant, from, order_booking_dates)
    session.order_booking_date_selected!
    session.data["order_booking_dates"] = order_booking_dates
    session.save!

    text = "Please choose shift:"
    Whatsapp::WhatsappService.send_shift_selection(tenant, from, text)
  end

  def self.handle_order_booking_shift_selection(session, tenant, from, order_booking_shift)
    session.order_booking_shift_selected!
    session.data["order_booking_shift"] = order_booking_shift
    session.save!

     Whatsapp::WhatsappService.send_interactive_order_booking_confirmation(tenant, from)
  end

  def self.handle_order_booking_confirmation(session, tenant, from)
    session.order_booking_confirmed!
    session.data["order_booking"] = "confirmed"
    session.save
    session.reset!
    Whatsapp::WhatsappService.send_order_booking_confirmed(tenant, from)
  end

  def self.handle_order_booking_cancellation(session, tenant, from)
    session.order_booking_cancelled!
    session.data["order_booking"] = "Cancelled"
    session.save
    session.reset!
    Whatsapp::WhatsappService.send_order_booking_cancelled(tenant, from)
  end

  # ================= Order Change methods handlers =============================

  def self.handle_order_change_request(session, tenant, from)
    session.order_change_request!
    message = <<~MSG
      Please enter the date(s) for which you want to change the order.

      • For a *single date*: `yyyy-mm-dd`  
        Example: `2025-12-12`

      • For a *date range*: `yyyy-mm-dd to yyyy-mm-dd`  
        Example: `2025-12-22 to 2025-12-28`
    MSG

    Whatsapp::WhatsappService.send_text(tenant, from, message.strip)
  end

  def self.handle_order_change_date_selection(session, tenant, from, order_change_dates)
    session.order_change_date_selected!
    session.data["order_change_dates"] = order_change_dates
    session.save!

    text = "Please choose shift:"
    Whatsapp::WhatsappService.send_shift_selection(tenant, from, text)
  end

  def self.handle_order_change_shift_selection(session, tenant, from, order_change_shift)
    session.order_change_shift_selected!
    session.data["order_change_shift"] = order_change_shift
    session.save!

    # Now we will reply with products.
    Whatsapp::WhatsappService.send_order_change_product_selection(session, tenant, from)
  end
  
  def self.handle_order_change_product_selection(session, tenant, from, product_ids)
    session.order_change_product_selected!
    Whatsapp::WhatsappService.send_order_change_quantity_selection(session, tenant, from, product_ids)
  end

  def self.handle_order_change_quantity_selection(session, tenant, from, quantities)
    session.order_change_quantity_selected!

    data = session.data || {}
    product_mapping = data["selected_product_for_order_change"] || []
    product_mapping.each_with_index do |prod, index|
      prod["new_qty"] = quantities[index] || prod["qty"] #if user chhose products, but for some product not given the new qty, then old qty applied.
    end
    session.save

    Whatsapp::WhatsappService.send_interactive_order_change_confirmation(session, tenant, from)
  end

  def self.handle_order_change_confirmation(session, tenant, from)
    session.order_change_confirmed!
    session.data["order_change"] = "confirmed"
    session.save
    session.reset!
    Whatsapp::WhatsappService.send_order_change_confirmed(tenant, from)
  end

  def self.handle_order_change_cancellation(session, tenant, from)
    session.order_change_cancelled!
    session.data["order_change"] = "Cancelled"
    session.save
    session.reset!
    Whatsapp::WhatsappService.send_order_change_cancelled(tenant, from)
  end
end
