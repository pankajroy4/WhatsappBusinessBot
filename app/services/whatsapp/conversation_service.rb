# app/services/whatsapp/conversation_service.rb
class Whatsapp::ConversationService
  BUTTON_ROUTES = {
    # Direct system actions (handled inline, not via handlers)
    "VIEW_CATALOG" => :send_catalog,
    "MORE_ACTION" => :send_more_menu,

    "REQUEST_LEAVE" => { handler: "Whatsapp::Handlers::LeaveHandler", method: :start },

    "CANCEL_ORDER" => { handler: "Whatsapp::Handlers::CancelOrderHandler", method: :start },
    "CONFIRM_CANCEL_ORDER" => { handler: "Whatsapp::Handlers::CancelOrderHandler", method: :confirm },
    "QUIT_CANCEL_ORDER" => { handler: "Whatsapp::Handlers::CancelOrderHandler", method: :quit },

    "ORDER_BOOKING" => { handler: "Whatsapp::Handlers::OrderBookingHandler", method: :start },
    "CONFIRM_ORDER_BOOKING" => { handler: "Whatsapp::Handlers::OrderBookingHandler", method: :confirm },
    "CANCEL_ORDER_BOOKING" => { handler: "Whatsapp::Handlers::OrderBookingHandler", method: :cancel },

    "CHANGE_ORDER" => { handler: "Whatsapp::Handlers::OrderChangeHandler", method: :start },
    "CONFIRM_ORDER_CHANGE" => { handler: "Whatsapp::Handlers::OrderChangeHandler", method: :confirm },
    "CANCEL_ORDER_CHANGE" => { handler: "Whatsapp::Handlers::OrderChangeHandler", method: :cancel },
  }.freeze

  attr_reader :tenant, :from, :message, :session, :messaging_service

  def initialize(tenant:, from:, message:)
    @tenant = tenant
    @from = from
    @message = message
    @session = Session.find_or_create_by!(tenant: tenant, phone: from)
    @messaging_service = Whatsapp::MessagingService.new(tenant)
  end

  # Entry point
  def self.call(tenant:, from:, message:)
    new(tenant: tenant, from: from, message: message).process
  end

  def process
    case message.dig("type")
    when "interactive"
      handle_interactive
    when "text"
      handle_text
    else
      messaging_service.send_text(from, "Sorry, I couldn't process that. Reply 'menu' to start.")
    end
  end

  # Inline (public) actions — called from BUTTON_ROUTES
  def send_more_menu
    messaging_service.send_interactive_more_menu(from)
  end

  def send_catalog
    # Text can be dynamic , fetch from tenant or waba
    text = "Hello, Welcome to SimpleDairy catlog! Thanks for your interest. Select an item to view details."
    messaging_service.send_catalog(from, text)
  end

  private

  # ---------------- Interactive Messages ----------------
  def handle_interactive
    id = extract_interactive_id(message["interactive"])
    return handle_unknown_choice unless id

    route = BUTTON_ROUTES[id]
    return handle_unknown_choice unless route

    # Direct system actions (no handler)
    if route.is_a?(Symbol)
      public_send(route)
      return
    end

    # Otherwise, delegate to handler
    handler_class = route[:handler].constantize
    handler = handler_class.new(tenant, from, session)
    handler.public_send(route[:method])
  end

  def extract_interactive_id(interactive)
    interactive.dig("button_reply", "id") || interactive.dig("list_reply", "id")
  end

  # ---------------- Text Messages ----------------
  def handle_text
    text = message.dig("text", "body").to_s.strip

    # quick menu command
    # Note: Here we can reset the state. Need clearification.
    return start_menu if text.downcase == "menu"

    # if user types anything initially (idle session)
    if session.idle? || session.menu?
      return start_menu
    end

    handler = handler_for_state
    if handler
      handler.handle_text(text)
    else
      session.reset! rescue nil
      messaging_service.send_text(from, "Sorry, I couldn't process that. Please reply 'menu' to start.")
    end
  end

  # ---------------- Menu ----------------
  def start_menu
    session.show_menu! unless session.menu?
    messaging_service.send_interactive_greeting_menu(from)
  end

  # ---------------- Unknown ----------------
  def handle_unknown_choice
    messaging_service.send_text(from, "I didn't understand that choice. Reply 'menu' to see options.")
  end

  # ---------------- Session-based Handlers ----------------
  def handler_for_state
    mapping = {
      # Leaves
      "leave_request" => "Whatsapp::Handlers::LeaveHandler",

      # Cancel Order
      "cancel_order_request" => "Whatsapp::Handlers::CancelOrderHandler",
      "cancel_order_date_selected" => "Whatsapp::Handlers::CancelOrderHandler",
      "cancel_order_shift_selected" => "Whatsapp::Handlers::CancelOrderHandler",
      "cancel_order_product_selected" => "Whatsapp::Handlers::CancelOrderHandler",

      # Order Booking
      "order_booking_request" => "Whatsapp::Handlers::OrderBookingHandler",
      "order_booking_product_selected" => "Whatsapp::Handlers::OrderBookingHandler",
      "order_booking_quantity_selected" => "Whatsapp::Handlers::OrderBookingHandler",
      "order_booking_date_selected" => "Whatsapp::Handlers::OrderBookingHandler",
      "order_booking_shift_selected" => "Whatsapp::Handlers::OrderBookingHandler",

      # Order Change
      "order_change_request" => "Whatsapp::Handlers::OrderChangeHandler",
      "order_change_date_selected" => "Whatsapp::Handlers::OrderChangeHandler",
      "order_change_shift_selected" => "Whatsapp::Handlers::OrderChangeHandler",
      "order_change_product_selected" => "Whatsapp::Handlers::OrderChangeHandler",
      "order_change_quantity_selected" => "Whatsapp::Handlers::OrderChangeHandler",
    }

    klass_name = mapping[session.state]
    klass_name&.constantize&.new(tenant, from, session)
  end
end
