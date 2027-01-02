class Order < ApplicationRecord
  belongs_to :user

  enum :status, { pending: 0, paid: 1, cancelled: 2, failed: 3 }, default: :pending
  
  before_validation :assign_order_code, on: :create

  validates :order_code, presence: true, uniqueness: true
  validates :amount, numericality: { only_integer: true, greater_than: 0 }
  validates :currency, presence: true
  # Không thêm `uniqueness`: để unique index [user_id, idempotency_key] ném RecordNotUnique,
  # Orders::CreateService bắt lỗi đó và trả lại đơn cũ (200). Nếu validate ở đây, 2 request
  # song song có thể nhận RecordInvalid (422) thay vì đơn cũ.
  validates :idempotency_key, presence: true
  validates :request_digest, presence: true

  private

  def assign_order_code
    self.order_code ||= "ORD-#{SecureRandom.hex(4).upcase}"
  end
end
