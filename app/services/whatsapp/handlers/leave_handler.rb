# frozen_string_literal: true
module Whatsapp
  module Handlers
    class LeaveHandler < BaseHandler
      def start
        session.leave_request! # uses AASM event
        message = <<~MSG
          Please enter the date(s) for which you want *leave*.

          • For a *single date*: `DD-MM-YYYY`
            Example: `12-08-2025`

          • For a *date range*: `DD-MM-YYYY to DD-MM-YYYY`
            Example: `12-08-2025 to 18-08-2025`
        MSG
        messaging.send_text(from, message.strip)
      end

      def handle_text(text)
        if session.leave_request?
          ok, date_str = Whatsapp::InputValidator.validate_date_input(text)
          return messaging.send_text(from, date_str) unless ok

          # TODO: Do actual leaves validation.
          session.reset!
          messaging.send_text(from, "Leave request received for: #{date_str}")
        end
      end
    end
  end
end
