# frozen_string_literal: true

module Whatsapp
  class MessagingService
    HEADER_IMAGE_LINK = "https://play-lh.googleusercontent.com/NJ1Yz93X4DKMEssUnNt2upiTiSgSi6goIpU4ko7J2IIcUwVZc5p_XzgzXgzUNuqOUnyg"

    def initialize(tenant)
      @tenant = tenant
      @client = Whatsapp::ApiClient.new(tenant)
    end

    # Simplest text
    def send_text(to, text)
      payload = Whatsapp::MessageBuilder::TextMessage.build(to: to, text: text)
      @client.post_message(payload)
    end

    # Buttons
    def send_buttons(to, body:, buttons:, header: nil, footer: nil, image_link: nil)
      payload = Whatsapp::MessageBuilder::ButtonMessage.build(
        to: to, body: body, buttons: buttons, header: header, footer: footer, image_link: image_link,
      )
      @client.post_message(payload)
    end

    # Lists
    def send_list(tenant, to, header:, body:, button_text:, sections:)
      payload = Whatsapp::MessageBuilder::ListMessage.build(
        to: to, header: header, body: body, button_text: button_text, sections: sections,
      )
      @client.post_message(payload)
    end

    # Catalog
    def send_catalog(to, body_text)
      payload = Whatsapp::MessageBuilder::CatalogMessage.build(to: to, body_text: body_text)
      @client.post_message(payload)
    end

    # -------------------------------- menus used by ConversationService ----------------------------------

    def send_interactive_greeting_menu(to)
      buttons = [
        { id: "CANCEL_ORDER", title: "Cancel Order" },
        { id: "CHANGE_ORDER", title: "Change Order" },
        { id: "MORE_ACTION", title: "More Action" },
      ]
      send_buttons(to,
                   body: "Welcome to SimpleDairy! Please choose an option:",
                   buttons: buttons,
                   footer: "SimpleDairy - Daily Dairy needs Solution",
                   image_link: HEADER_IMAGE_LINK)
    end

    def send_interactive_more_menu(to)
      buttons = [
        { id: "VIEW_CATALOG", title: "View Products" },
        { id: "REQUEST_LEAVE", title: "Request Leave" },
        { id: "ORDER_BOOKING", title: "Place Order" },
      ]
      send_buttons(to,
                   body: "More actions:",
                   buttons: buttons,
                   footer: "SimpleDairy - Daily Dairy needs Solution",
                   image_link: HEADER_IMAGE_LINK)
    end

    # Shift selection (buttons)
    def send_shift_selection(to, text = "Please choose shift:")
      buttons = [
        { id: "SHIFT_MORNING", title: "Morning" },
        { id: "SHIFT_EVENING", title: "Evening" },
        { id: "SHIFT_BOTH", title: "Both" },
      ]
      send_buttons(to, body: text, buttons: buttons)
    end

    # --------------------------------- Order Booking helpers -----------------------------------------------
    def send_order_booking_products(session, to)
      all_products = load_products(:all_products)
      indexed_products = []
      product_lines = all_products.each_with_index.map do |item, index|
        indexed_products << { "index" => index + 1, "product_id" => item["id"] }
        "#{index + 1}️⃣ #{item["name"]} - ₹#{item["price"]}/#{item["unit"]}"
      end.join("\n")

      session.data["order_booking_product_mapping"] = indexed_products
      session.save!

      message_text = <<~MSG
        Please select the products you want to order:
        #{product_lines}

        Please reply with the number(s) of the items you want to order.
        Example: *1,3*
      MSG

      send_text(to, message_text.strip)
    end

    def send_order_booking_product_quantity_selection(session, to, selected_product_ids)
      data = session.data || {}
      selected_products = load_products(:all_products).select { |p| selected_product_ids.include?(p["id"]) }

      data["selected_product_for_order_booking"] = selected_products
      session.save!

      product_lines = selected_products.each_with_index.map do |item, idx|
        "#{idx + 1}️⃣  • #{item["name"]} – ₹#{item["price"]}/#{item["unit"]}"
      end.join("\n")

      message_text = <<~MSG
        You have selected the following product(s):
        #{product_lines}

        Please enter the quantities for each, separated by commas in selected products order.
        Example: 1.5, 0.5
        *Quantity will be treated as per the given Unit*
      MSG

      send_text(to, message_text.strip)
    end

    def send_interactive_order_booking_confirmation(session, to)
      data = session.data || {}
      selected_products = data["selected_product_for_order_booking"] || []
      shift = data["order_booking_shift"] || "Not specified"
      dates = data["order_booking_dates"] || []

      total_value = 0.0
      product_lines = selected_products.each_with_index.map do |item, index|
        qty = item["qty"]
        product_value = (qty * item["price"]).round(2)
        total_value += product_value
        "#{index + 1}️⃣  • #{item["name"]} - #{qty} #{item["unit"]} × ₹#{item["price"]} = ₹#{product_value}"
      end.join("\n")

      formatted_dates = format_dates(dates)

      message_text = <<~MSG
        *Your Order Summary:* 
        #{product_lines}

        Total: *₹#{total_value}*
        Scheduled order date: *#{formatted_dates}*
        Order delivery shift: *#{shift.capitalize}*
      MSG

      buttons = [
        { id: "CONFIRM_ORDER_BOOKING", title: "Confirm" },
        { id: "CANCEL_ORDER_BOOKING", title: "Cancel" },
      ]

      send_buttons(to, body: message_text.strip, buttons: buttons)
    end

    def send_order_booking_confirmed(to)
      send_text(to, "*Thank you!*♥️\n*Your order has been confirmed!*🎉\nReply menu to explore more!")
    end

    def send_order_booking_cancelled(to)
      send_text(to, "Your order has been cancelled as per your request. If this was a mistake, reply *menu* to place a new order.")
    end

    # ---------------------------------- Order Change helpers ------------------------------------------

    def send_order_change_product_selection(session_obj, to)
      indexed_products = []
      change_products = load_products(:change_order_products)

      product_lines = change_products.each_with_index.map do |item, index|
        indexed_products << { "index" => index + 1, "product_id" => item["id"], "qty" => item["qty"] }
        "#{index + 1}️⃣ #{item["name"]} - ₹#{item["price"]}/#{item["unit"]}, Qty - #{item["qty"]} #{item["unit"]}"
      end.join("\n")

      session_obj.data ||= {}
      session_obj.data["order_change_product_mapping"] = indexed_products
      session_obj.save!

      message_text = <<~MSG
        Sure! Here is your order: 
        #{product_lines}

        Please reply with the number(s) of the items you want to change:
        Example: *1,3*
      MSG

      send_text(to, message_text.strip)
    end

    def send_order_change_quantity_selection(session_obj, to, selected_product_ids)
      data = session_obj.data || {}

      change_products = load_products(:change_order_products)
      selected_products = change_products.select { |p| selected_product_ids.include?(p["id"]) }

      data["selected_product_for_order_change"] = selected_products
      session_obj.data = data
      session_obj.save!

      product_lines = selected_products.each_with_index.map do |item, index|
        "#{index + 1}️⃣  • #{item["name"]} – ₹#{item["price"]}/#{item["unit"]}, Qty - #{item["qty"]} #{item["unit"]}"
      end.join("\n")

      message_text = <<~MSG
        You have selected the following product(s):
        #{product_lines}

        Please enter the new quantity for each, separated by commas in selected products order.
        Example: 1.5, 0.5
        *Quantity will be treated as per the given Unit*
      MSG

      send_text(to, message_text.strip)
    end

    def send_interactive_order_change_confirmation(session_obj, to)
      data = session_obj.data || {}
      selected_products = data["selected_product_for_order_change"] || []
      shift = data["order_change_shift"] || "Not specified"
      dates = data["order_change_dates"] || []

      product_lines = selected_products.each_with_index.map do |item, index|
        "#{index + 1}️⃣ #{item["name"]} – ₹#{item["price"]}/#{item["unit"]}, Qty – _~#{item["qty"]} #{item["unit"]}~_ → *#{item["new_qty"]} #{item["unit"]}*"
      end.join("\n")

      formatted_dates = format_dates(dates)

      message_text = <<~MSG
        *Order Update Summary:* 
        #{product_lines}

        Oder will be updated for: *#{formatted_dates}*
        Order delivery shift: *#{shift.capitalize}*
      MSG

      buttons = [
        { id: "CONFIRM_ORDER_CHANGE", title: "Confirm" },
        { id: "CANCEL_ORDER_CHANGE", title: "Cancel" },
      ]

      send_buttons(to, body: message_text.strip, buttons: buttons)
    end

    def send_order_change_confirmed(to)
      send_text(to, "*Your order has been updated!*\nReply menu to explore more!")
    end

    def send_order_change_cancelled(to)
      send_text(to, "*Your order update has been cancelled!*\nReply menu to explore more!")
    end

    # ---------------------------------- Cancel Order helpers --------------------------------------------

    def send_cancel_order_product_selection(session, to)
      products = load_products(:products)
      indexed_products = []
      product_lines = products.each_with_index.map do |item, index|
        indexed_products << { "index" => index + 1, "product_id" => item["id"] }
        "#{index + 1}️⃣ #{item["name"]} - ₹#{item["price"]}/#{item["unit"]}"
      end.join("\n")

      session.data["cancel_order_product_mapping"] = indexed_products
      session.save!

      message_text = <<~MSG
        Sure! Here is your recent order: 
        #{product_lines}

        Please reply with the number(s) of the items you want to cancel.
        Example: *1,3*
      MSG

      send_text(to, message_text.strip)
    end

    def send_interactive_cancel_order_confirmation(session, to, selected_product_ids)
      data = session.data || {}
      products = load_products(:products)
      shift = data["cancel_order_shift"] || "Not specified"
      dates = data["cancel_order_dates"] || []
      selected_products = products.select { |p| selected_product_ids.include?(p["id"]) }

      product_lines = selected_products.each_with_index.map do |item, index|
        "#{index + 1}️⃣  • #{item["name"]} – ₹#{item["price"]}"
      end.join("\n")

      formatted_dates = format_dates(dates)

      message_text = <<~MSG
        You have selected the following product(s) to cancel:
        #{product_lines}

        Dates for which order will be cancelled:
        #{formatted_dates}

        Current delivery shift: *#{shift.capitalize}*

        Do you want to confirm the cancellation?
      MSG

      buttons = [
        { id: "CONFIRM_CANCEL_ORDER", title: "Confirm" },
        { id: "QUIT_CANCEL_ORDER", title: "Quit" },
      ]

      send_buttons(to, body: message_text.strip, buttons: buttons)
    end

    def send_cancel_order_confirmed(to)
      message = <<~MSG
        *Your cancel order request has been accepted!*
        We have recorded your cancellation successfully.  

        Thank you for using our service.
      MSG

      send_text(to, message)
    end

    def send_cancel_order_quit(to)
      message = <<~MSG
        *You have quited the cancel order process.*
        No changes have been made to your orders.
      MSG

      send_text(to, message)
    end

    private

    # Load product lists from database
    def load_products(key)
      cfg = Rails.application.config_for(:whatsapp_products) rescue nil
      return cfg[key.to_s] if cfg && cfg[key.to_s].present?

      case key
      when :products
        [
          { "id" => "fdhs437hsd", "name" => "Red Shoes", "price" => 1499, "unit" => "piece" },
          { "id" => "pmf9423hr", "name" => "Blue Jeans", "price" => 2299, "unit" => "piece" },
          { "id" => "vnd392hfa", "name" => "Leather Belt", "price" => 799, "unit" => "piece" },
        ]
      when :all_products
        [
          { "id" => "fdhs437hsd", "name" => "Red Shoes", "price" => 1499, "unit" => "piece" },
          { "id" => "pmf9423hr", "name" => "Blue Jeans", "price" => 2299, "unit" => "piece" },
          { "id" => "vnd392hfa", "name" => "Leather Belt", "price" => 799, "unit" => "piece" },
          { "id" => "fdhscxf78r", "name" => "Milk", "price" => 50, "unit" => "Liter" },
          { "id" => "pmf85h4gdf", "name" => "Paneer", "price" => 225, "unit" => "KG" },
          { "id" => "vxn8nxgtt", "name" => "Oil", "price" => 160, "unit" => "Liter" },
        ]
      when :change_order_products
        [
          { "id" => "fdhscxf78r", "name" => "Milk", "price" => 50, "unit" => "Liter", "qty" => 5 },
          { "id" => "pmf85h4gdf", "name" => "Paneer", "price" => 225, "unit" => "KG", "qty" => 3 },
          { "id" => "vxn8nxgtt", "name" => "Oil", "price" => 160, "unit" => "Liter", "qty" => 6 },
        ]
      else
        []
      end
    end

    def format_dates(dates)
      Array(dates).map do |d|
        if d.to_s.include?("to")
          start_date, end_date = d.split(" to ").map { |x| Date.parse(x).strftime("%b %d, %Y") rescue x }
          "#{start_date} to #{end_date}"
        else
          Date.parse(d).strftime("%b %d, %Y") rescue d
        end
      end.join(", ")
    end
  end
end
