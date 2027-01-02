# app/controllers/webhooks/payments_controller.rb
module Webhooks
  class PaymentsController < ApplicationController
    # Nếu dùng xác thực Bearer token toàn cục trong ApplicationController, nhớ bỏ qua ở đây:
    # skip_before_action :authenticate_user!

    def create
      raw_payload = request.raw_post
      signature   = request.headers["X-Signature"] # Tên header tùy cổng (VD: Stripe-Signature, X-Signature...)

      unless valid_signature?(raw_payload, signature)
        return render json: { error: "Invalid signature" }, status: :unauthorized
      end

      event_data = JSON.parse(raw_payload)

      # Đẩy sang background job để trả về 200 OK ngay trong vài mili-giây
      ProcessPaymentWebhookJob.perform_later(event_data)

      head :ok
    rescue JSON::ParserError
      render json: { error: "Invalid JSON" }, status: :bad_request
    end

    private

    def valid_signature?(payload, signature)
      return false if signature.blank?

      secret = ENV["PAYMENT_WEBHOOK_SECRET"]
      expected_signature = OpenSSL::HMAC.hexdigest("SHA256", secret, payload)

      # Dùng secure_compare để chống tấn công timing attack
      ActiveSupport::SecurityUtils.secure_compare(expected_signature, signature)
    end
  end
end
