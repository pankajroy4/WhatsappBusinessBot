module Api
  module V1
    class WebhooksController < ApplicationController
      skip_before_action :verify_authenticity_token
      before_action :verify_signature, only: [:receive]

      def verify
        mode = params["hub.mode"]
        token = params["hub.verify_token"]
        challenge = params["hub.challenge"]

        tenant = Tenant.find_by(webhook_verify_token: token)
        if tenant && mode == "subscribe"
          Rails.logger.info("\n***** Webhook verified for tenant #{tenant.name} *****")
          WHATSAPP_LOGGER.info("***** Webhook verified for tenant #{tenant.name} - #{tenant.id} *****\n")
          render plain: challenge, status: 200
        else
          head :forbidden
        end
      end

      def receive
        body = params.to_unsafe_h
        unless body["entry"]
          return head :bad_request
        end

        body["entry"].each do |entry|
          waba_id = entry["id"]
          tenant = Tenant.find_by(waba_id: waba_id)
          unless tenant
            Rails.logger.warn("\n***** Tenant not found for waba_id=#{waba_id} *****")
            WHATSAPP_LOGGER.warn("***** Tenant not found for waba_id=#{waba_id} *****\n")
            next
          end

          (entry["changes"] || []).each do |change|
            value = change["value"]
            next unless value

            (value["messages"] || []).each do |message|
              msg_id = message["id"]
              from = message["from"]

              DedupService.process_once(tenant.id, msg_id) do
                if message["type"] == "interactive"
                  interactive = message["interactive"]
                  if interactive["type"] == "button_reply"
                    ConversationService.handle_interactive_reply(tenant, from, interactive["button_reply"]["id"])
                  elsif interactive["type"] == "list_reply"
                    ConversationService.handle_interactive_reply(tenant, from, interactive["list_reply"]["id"])
                  end
                elsif message["type"] == "text"
                  text = message.dig("text", "body").to_s.strip
                  if text.downcase == "menu"
                    ConversationService.start_menu(tenant, from)
                  else
                    ConversationService.handle_user_text(tenant, from, text)
                  end
                end
              end
            end
          end
        end

        head :ok
      end

      private

      def verify_signature
        signature = request.headers["X-Hub-Signature-256"]
        return head :forbidden unless signature

        body = request.raw_post
        expected = "sha256=" + OpenSSL::HMAC.hexdigest(
          "sha256",
          Rails.application.credentials.dig(:whatsapp, :app_secret),
          body
        )

        head :forbidden unless Rack::Utils.secure_compare(expected, signature)
      end
    end
  end
end
