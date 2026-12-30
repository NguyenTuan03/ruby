require "digest"

module Orders
  # Service tạo đơn hàng kèm xử lý Idempotency theo từng user.
  class CreateService
    DEFAULT_CURRENCY = "VND".freeze

    # Entry point chuẩn của Service Object: `Orders::CreateService.call(...)`
    def self.call(user:, idempotency_key:, params:)
      new(user: user, idempotency_key: idempotency_key, params: params).call
    end

    def initialize(user:, idempotency_key:, params:)
      @user = user
      @idempotency_key = idempotency_key
      @params = params
    end

    def call
      digest = build_request_digest

      # 1. Nếu user đã từng dùng key này -> trả đơn cũ (200) hoặc báo 409 nếu khác payload
      existing_order = @user.orders.find_by(idempotency_key: @idempotency_key)
      return resolve_existing_order(existing_order, digest) if existing_order.present?

      # 2. Chưa có -> tạo đơn mới (201)
      order = @user.orders.create!(
        amount: @params[:amount],
        currency: normalized_currency,
        idempotency_key: @idempotency_key,
        request_digest: digest
      )

      { order: order, replayed: false }
    rescue ActiveRecord::RecordNotUnique
      # Phòng race condition khi 2 request bấm đúp tới cùng 1 mili-giây
      existing_order = @user.orders.find_by!(idempotency_key: @idempotency_key)
      resolve_existing_order(existing_order, digest)
    rescue ActiveRecord::RecordInvalid => e
      { error: e.record.errors.full_messages.to_sentence, status: :unprocessable_content }
    end

    private

    def resolve_existing_order(existing_order, digest)
      if existing_order.request_digest != digest
        return {
          error: "Idempotency-Key already used with different payload",
          status: :conflict
        }
      end

      { order: existing_order, replayed: true }
    end

    def normalized_currency
      (@params[:currency].presence || DEFAULT_CURRENCY).to_s.upcase
    end

    def build_request_digest
      normalized_payload = {
        amount: @params[:amount].to_s,
        currency: normalized_currency
      }
      Digest::SHA256.hexdigest(normalized_payload.to_json)
    end
  end
end
