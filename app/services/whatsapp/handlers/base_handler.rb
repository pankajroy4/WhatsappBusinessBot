# frozen_string_literal: true

module Whatsapp
  module Handlers
    class BaseHandler
      include Whatsapp::InputValidator
      attr_reader :tenant, :from, :session, :messaging

      def initialize(tenant, from, session)
        @tenant = tenant
        @from = from
        @session = session
        @messaging = Whatsapp::MessagingService.new(tenant)
      end

      def handle_text(_text)
        if session.idle?
          session.show_menu! unless session.menu?
          messaging.send_interactive_greeting_menu(from)
          return
        end

        session.reset! rescue nil
        messaging.send_text(from, "Sorry, I couldn't process that. Reply 'menu' to start.")
      end

      def handle_interactive_reply(_payload)
        messaging.send_text(from, "I couldn't understand that action. Reply 'menu' to start.")
      end

      protected

      def parse_indices(text)
        text.to_s.split(",").map(&:strip).reject(&:empty?).map(&:to_i)
      end

      def parse_quantities(text)
        text.to_s.split(",").map(&:strip).reject(&:empty?).map(&:to_f)
      end

      def ask_for_dates(msg_placeholder:)
        message = <<~MSG
          Please enter the date(s) for which you want #{msg_placeholder}

          • For a *single date*: `DD-MM-YYYY`
            Example: `12-08-2025`

          • For a *date range*: `DD-MM-YYYY to DD-MM-YYYY`
            Example: `12-08-2025 to 18-08-2025`
        MSG
        messaging.send_text(from, message.strip)
      end
    end
  end
end
