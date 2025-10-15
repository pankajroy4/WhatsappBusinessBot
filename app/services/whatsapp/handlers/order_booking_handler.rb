# frozen_string_literal: true
module Whatsapp
  module Handlers
    class OrderBookingHandler < BaseHandler
      def start
        session.order_booking_request!
        messaging.send_order_booking_products(session, from)
      end

      def handle_text(text)
        case session.state
        when "order_booking_request"
          input_ids = parse_indices(text)
          handle_order_booking_product_selection(input_ids)
        when "order_booking_product_selected"
          quantities = parse_quantities(text)
          handle_order_booking_quantity_selection(quantities)
        when "order_booking_quantity_selected"
          handle_order_booking_date_selection(text)
        when "order_booking_date_selected"
          handle_order_booking_shift_selection(text)
        else
          super
        end
      end

      def handle_order_booking_product_selection(input_ids)
        key = "order_booking_product_mapping"
        ok, result = Whatsapp::InputValidator.validate_selected_product_numbers(input_ids, session, key)
        return messaging.send_text(from, result) unless ok

        session.order_booking_product_selected!
        messaging.send_order_booking_product_quantity_selection(session, from, result)
      end

      def handle_order_booking_quantity_selection(quantities)
        data = session.data
        product_mapping = data["selected_product_for_order_booking"] || []
        selected_product_count = product_mapping.count

        ok, result = Whatsapp::InputValidator.valid_quantity_list?(quantities, selected_product_count)
        return messaging.send_text(from, result) unless ok

        product_mapping.each_with_index { |prod, i| prod["qty"] = result[i] }
        session.save!

        session.order_booking_quantity_selected!

        message = <<~MSG
          Please enter the date(s) for which you want order booking.

          • For a *single date*: `DD-MM-YYYY`
            Example: `12-08-2025`

          • For a *date range*: `DD-MM-YYYY to DD-MM-YYYY`
            Example: `12-08-2025 to 18-08-2025`
        MSG

        messaging.send_text(from, message.strip)
      end

      def handle_order_booking_date_selection(dates_text)
        ok, date_str = Whatsapp::InputValidator.validate_date_input(dates_text)
        return messaging.send_text(from, date_str) unless ok

        session.order_booking_date_selected!
        session.data["order_booking_dates"] = date_str
        session.save!
        messaging.send_shift_selection(from, "Please choose shift:")
      end

      def handle_order_booking_shift_selection(text)
        ok, shift = Whatsapp::InputValidator.validate_shift_input(text)
        return messaging.send_text(from, shift) unless ok

        session.order_booking_shift_selected!
        session.data["order_booking_shift"] = shift
        session.save!
        messaging.send_interactive_order_booking_confirmation(session, from)
      end

      # interactive button replies
      def confirm
        session.order_booking_confirmed!
        session.data["order_booking"] = "confirmed"
        session.save!
        session.reset!
        messaging.send_order_booking_confirmed(from)
      end

      def cancel
        session.order_booking_cancelled!
        session.data["order_booking"] = "Cancelled"
        session.save!
        session.reset!
        messaging.send_order_booking_cancelled(from)
      end
    end
  end
end
