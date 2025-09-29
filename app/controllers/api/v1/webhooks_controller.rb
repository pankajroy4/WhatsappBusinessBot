# =================== app/controllers/api/v1/webhooks_controller.rb ======================
module Api
  module V1
    class WebhooksController < ApplicationController
      skip_before_action :verify_authenticity_token
      before_action :verify_signature, only: [:receive]

      def verify
        if Whatsapp::WebhookVerificationService.call(params)
          render plain: params["hub.challenge"], status: :ok
        else
          head :forbidden
        end
      end

      def receive
        Whatsapp::WebhookProcessorService.call(params.to_unsafe_h)
        head :ok
      rescue Whatsapp::WebhookProcessorService::InvalidPayloadError
        head :bad_request
      end

      private

      def verify_signature
        return head :forbidden unless Whatsapp::SignatureVerifierService.call(
          request.raw_post,
          request.headers["X-Hub-Signature-256"]
        )
      end
    end
  end
end
