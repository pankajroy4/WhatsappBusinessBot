# frozen_string_literal: true

module Whatsapp
  module Messaging
    class CancelOrderMessagingService < BaseMessagingService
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
    end
  end
end
