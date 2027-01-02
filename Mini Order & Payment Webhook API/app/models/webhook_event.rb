class WebhookEvent < ApplicationRecord
  # Không thêm `uniqueness: true`: để unique index trong DB ném RecordNotUnique,
  # nếu không event trùng sẽ thành RecordInvalid (422) thay vì 200.
  validates :event_id, presence: true
end
