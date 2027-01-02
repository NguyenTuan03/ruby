# app/jobs/process_payment_webhook_job.rb
class ProcessPaymentWebhookJob < ApplicationJob
  queue_as :default

  def perform(event_data)
    transaction_id = event_data["transaction_id"]
    order_code     = event_data["order_code"]
    status         = event_data["status"]

    # 1. Chống xử lý trùng lặp (Idempotency)
    return if PaymentEvent.exists?(transaction_id: transaction_id)

    ActiveRecord::Base.transaction do
      PaymentEvent.create!(transaction_id: transaction_id, raw_data: event_data)

      order = Order.find_by!(code: order_code)
      return if order.paid?

      if status == "PAID"
        order.update!(status: :paid, paid_at: Time.current)

        # Gọi lại SlackNotificationJob bạn đã làm ở bước trước!
        SlackNotificationJob.perform_later(
          text: "💰 Đơn hàng ##{order.code} đã thanh toán thành công (#{order.total}đ)!"
        )
      end
    end
  end
end
