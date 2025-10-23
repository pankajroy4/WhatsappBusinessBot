# frozen_string_literal: true

module Whatsapp
  module Messaging
    class OrderBookingMessagingService < BaseMessagingService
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
    end
  end
end
