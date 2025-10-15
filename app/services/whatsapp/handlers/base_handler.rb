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
    end
  end
end
