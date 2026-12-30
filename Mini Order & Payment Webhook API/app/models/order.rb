class Order < ApplicationRecord
  belongs_to :user

  enum :status, { pending: 0, paid: 1, cancelled: 2, failed: 3 }, default: :pending
  
  before_validation :assign_order_code, on: :create

  validates :order_code, presence: true, uniqueness: true
  validates :amount, numericality: { only_integer: true, greater_than: 0 }
  validates :currency, presence: true
  validates :idempotency_key, presence: true, uniqueness: { scope: :user_id }
  validates :request_digest, presence: true

  private

  def assign_order_code
    self.order_code ||= "ORD-#{SecureRandom.hex(4).upcase}"
  end
end
