# frozen_string_literal: true

module Whatsapp
  class MessagingService
    HEADER_IMAGE_LINK = "https://play-lh.googleusercontent.com/NJ1Yz93X4DKMEssUnNt2upiTiSgSi6goIpU4ko7J2IIcUwVZc5p_XzgzXgzUNuqOUnyg"

    attr_reader :tenant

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
        { id: "CANCEL_ORDER", title: t("buttons.cancel_order") },
        { id: "CHANGE_ORDER", title: t("buttons.change_order") },
        { id: "MORE_ACTION", title: t("buttons.more_action") }
      ]

      send_buttons(to,
        body: t("greeting.welcome", shop_name: tenant.name),
        buttons: buttons,
        footer: t("greeting.footer", shop_name: tenant.name),
        image_link: HEADER_IMAGE_LINK
      )
    end

    def send_interactive_more_menu(to)
      buttons = [
        { id: "VIEW_CATALOG", title: t("buttons.view_catalog") },
        { id: "REQUEST_LEAVE", title: t("buttons.request_leave") },
        { id: "ORDER_BOOKING", title: t("buttons.order_booking") }
      ]
      send_buttons(to,
                   body: t("greeting.welcome", shop_name: tenant.name),
                   buttons: buttons,
                   footer: t("greeting.footer", shop_name: tenant.name),
                   image_link: HEADER_IMAGE_LINK)
    end

    # Shift selection (buttons)
    def send_shift_selection(to, text = "Please choose shift:")
      buttons = [
        { id: "SHIFT_MORNING", title: t("buttons.morning") },
        { id: "SHIFT_EVENING", title: t("buttons.evening") },
        { id: "SHIFT_BOTH", title: t("buttons.both") }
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
          #{t("order_booking.select_products.body")}
          #{product_lines}

          #{t("order_booking.select_products.reply_instruction")}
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
        #{t("order_booking.select_quantities.header")}
        #{product_lines}

        #{t("order_booking.select_quantities.instruction")}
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
      locale_shift = t("shift.#{shift}")

      message_text = <<~MSG
        #{t("order_booking.confirmation.header")}
        #{product_lines}

        #{t("order_booking.confirmation.total", total_value: total_value)}
        #{t("order_booking.confirmation.date", dates: formatted_dates)}
        #{t("order_booking.confirmation.shift", shift: locale_shift)}
      MSG

      buttons = [
        { id: "CONFIRM_ORDER_BOOKING", title: t("buttons.confirm") },
        { id: "CANCEL_ORDER_BOOKING", title: t("buttons.cancel") }
      ]

      send_buttons(to, body: message_text.strip, buttons: buttons)
    end

    def send_order_booking_confirmed(to)
      text = t("order_booking.confirmed")
      send_text(to, text)
    end

    def send_order_booking_cancelled(to)
      text = t("order_booking.cancelled")
      send_text(to, text)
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
        #{t("order_change.select_products.body")}
        #{product_lines}

        #{t("order_change.select_products.reply_instruction")}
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
        #{t("order_change.select_quantities.header")}
        #{product_lines}

        #{t("order_change.select_quantities.instruction")}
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
      locale_shift = t("shift.#{shift}")

      message_text = <<~MSG
        #{t("order_change.confirmation.header")}
        #{product_lines}

        #{t("order_change.confirmation.date", dates: formatted_dates)}
        #{t("order_change.confirmation.shift", shift: locale_shift)}
      MSG

      buttons = [
        { id: "CONFIRM_ORDER_CHANGE", title: t("buttons.confirm") },
        { id: "CANCEL_ORDER_CHANGE", title: t("buttons.cancel") }
      ]

      send_buttons(to, body: message_text.strip, buttons: buttons)
    end

    def send_order_change_confirmed(to)
      send_text(to, t("order_change.confirmed"))
    end

    def send_order_change_cancelled(to)
      send_text(to, t("order_change.cancelled"))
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
        #{t("cancel_order.select_products.body")}
        #{product_lines}

        #{t("cancel_order.select_products.reply_instruction")}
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
      locale_shift = t("shift.#{shift}")

      message_text = <<~MSG
        #{t("cancel_order.confirmation.header")}
        #{product_lines}

        #{t("cancel_order.confirmation.date", dates: formatted_dates)}
        #{t("cancel_order.confirmation.shift", shift: locale_shift)}
        #{t("cancel_order.confirmation.footer")}
      MSG

      buttons = [
        { id: "CONFIRM_CANCEL_ORDER", title: t("buttons.confirm") },
        { id: "QUIT_CANCEL_ORDER", title: t("buttons.quit") }
      ]

      send_buttons(to, body: message_text.strip, buttons: buttons)
    end

    def send_cancel_order_confirmed(to)
      send_text(to, t("cancel_order.confirmed"))
    end

    def send_cancel_order_quit(to)
      send_text(to, t("cancel_order.quit"))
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
          { "id" => "vnd392hfa", "name" => "Leather Belt", "price" => 799, "unit" => "piece" }
        ]
      when :all_products
        [
          { "id" => "fdhs437hsd", "name" => "Red Shoes", "price" => 1499, "unit" => "piece" },
          { "id" => "pmf9423hr", "name" => "Blue Jeans", "price" => 2299, "unit" => "piece" },
          { "id" => "vnd392hfa", "name" => "Leather Belt", "price" => 799, "unit" => "piece" },
          { "id" => "fdhscxf78r", "name" => "Milk", "price" => 50, "unit" => "Liter" },
          { "id" => "pmf85h4gdf", "name" => "Paneer", "price" => 225, "unit" => "KG" },
          { "id" => "vxn8nxgtt", "name" => "Oil", "price" => 160, "unit" => "Liter" }
        ]
      when :change_order_products
        [
          { "id" => "fdhscxf78r", "name" => "Milk", "price" => 50, "unit" => "Liter", "qty" => 5 },
          { "id" => "pmf85h4gdf", "name" => "Paneer", "price" => 225, "unit" => "KG", "qty" => 3 },
          { "id" => "vxn8nxgtt", "name" => "Oil", "price" => 160, "unit" => "Liter", "qty" => 6 }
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

    def t(key, **opts)
      Whatsapp::I18nService.t(key, **opts)
    end
  end
end
