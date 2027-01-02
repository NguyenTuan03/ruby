module Webhooks
  # Nhận webhook từ cổng thanh toán. Endpoint public: không dùng JWT, xác thực bằng chữ ký HMAC.
  class PaymentsController < ApplicationController
    allow_unauthenticated_access only: :create
    before_action :verify_signature!

    # POST /api/v1/webhooks/payment
    # Payload: { "event_id": "evt_999", "order_id": 1, "status": "succeeded" }
    def create
      event = JSON.parse(request.raw_post)
      paid_order = nil

      # Lưu event và cập nhật đơn trong CÙNG transaction: lỗi ở bước nào thì hủy cả hai,
      # nên đối tác gửi lại vẫn xử lý được.
      ActiveRecord::Base.transaction do
        WebhookEvent.create!(event_id: event["event_id"])

        if event["status"] == "succeeded"
          order = Order.find(event["order_id"])
          order.update!(status: :paid)
          paid_order = order if order.saved_change_to_status?
        end
      end

      # Chỉ báo Slack sau khi transaction đã commit, và chỉ khi đơn vừa chuyển sang paid.
      SlackNotificationJob.perform_later(
        text: "💰 Đơn hàng #{paid_order.order_code} đã thanh toán thành công (#{paid_order.amount} #{paid_order.currency})!"
      ) if paid_order
      head :ok
    rescue ActiveRecord::RecordNotUnique
      # event_id đã có trong DB -> event đã xử lý rồi, trả 200 để đối tác ngừng gửi lại.
      head :ok
    rescue JSON::ParserError
      render_error(code: "BAD_REQUEST", message: "Invalid JSON", status: :bad_request)
    end

    private

    def verify_signature!
      # Ký trên raw_post (đúng từng byte đối tác gửi), không ký trên params đã parse.
      expected = OpenSSL::HMAC.hexdigest("SHA256", ENV.fetch("WEBHOOK_SECRET"), request.raw_post)
      received = request.headers["X-Webhook-Signature"].to_s

      # secure_compare so sánh với thời gian cố định để chống timing attack.
      return if ActiveSupport::SecurityUtils.secure_compare(expected, received)

      render_unauthorized("Invalid signature")
    end

    def notify_slack(order)
      SlackNotificationJob.perform_later(
        text: "💰 Đơn hàng #{order.order_code} đã thanh toán thành công (#{order.amount} #{order.currency})!"
      )
    end
  end
end
