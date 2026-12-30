# `<` là cú pháp kế thừa (inheritance): OrdersController kế thừa ApplicationController
# nên tự động thừa hưởng `before_action :require_authentication` (kiểm tra JWT) và Cookies.
class OrdersController < ApplicationController
  # `before_action` chạy các method này TRƯỚC khi vào action chính.
  # `%i[show update destroy]` là viết tắt của mảng Symbol `[:show, :update, :destroy]`.
  # Thứ tự rất quan trọng: `set_order` chạy trước để có `@order`, rồi `authorize_order_owner!` mới kiểm tra quyền trên `@order`.
  before_action :set_order, only: %i[show update destroy]
  before_action :authorize_order_owner!, only: %i[show update destroy]

  # GET /api/v1/orders
  def index
    # Toán tử 3 ngôi `điều_kiện ? giá_trị_đúng : giá_trị_sai`.
    # `.admin?` do `enum :role` trong User tự sinh ra (trả về true/false).
    # `order(id: :desc)` sắp xếp giảm dần theo `id` (dùng Symbol `:desc`).
    orders = Current.user.admin? ? Order.order(id: :desc) : Current.user.orders.order(id: :desc)
    # `render json: ...` serialize object/array thành JSON; `status: :ok` tương ứng HTTP 200.
    render json: { orders: orders }, status: :ok
  end

  # GET /api/v1/orders/:id
  def show
    # `@order` là biến instance (tạo ở `set_order`), dùng chung được giữa các method trong cùng 1 request.
    render json: { order: @order }, status: :ok
  end

  # POST /api/v1/orders
  def create
    # Đọc HTTP header từ `request.headers` (không phân biệt hoa thường với nhiều header chuẩn, nhưng nên viết đúng tên).
    idempotency_key = request.headers["Idempotency-Key"]
    # Statement modifier `... if điều_kiện` + `return` (early return).
    # Lưu ý: trong Rails, `render` KHÔNG tự dừng hàm! Phải có `return` đi kèm để không chạy tiếp xuống dưới (tránh DoubleRenderError).
    # `.blank?` là helper của Rails (true nếu nil, chuỗi rỗng "", hoặc toàn khoảng trắng).
    return render json: { error: "Idempotency-Key is required" }, status: :unprocessable_content if idempotency_key.blank?

    # `Orders::CreateService` dùng `::` để truy cập class nằm trong namespace/thư mục `app/services/orders/create_service.rb`.
    # Truyền keyword arguments (`user:`, `idempotency_key:`, `params:`) giúp không phụ thuộc thứ tự tham số.
    result = Orders::CreateService.call(
      user: Current.user,
      idempotency_key: idempotency_key,
      params: create_order_params
    )

    # `.present?` là ngược lại của `.blank?` (khác nil và không rỗng).
    return render json: { error: result[:error] }, status: result[:status] if result[:error].present?

    http_status = result[:replayed] ? :ok : :created
    render json: { order: result[:order] }, status: http_status
  end

  # PUT/PATCH /api/v1/orders/:id
  def update
    # `unless` là "trừ khi" (ngược lại của `if`, tương đương `if !@order.pending?`).
    # `.pending?` do `enum :status` trong Order tự sinh ra.
    return render json: { error: "Cannot modify a paid order" }, status: :unprocessable_content unless @order.pending?

    # `request.put?` kiểm tra HTTP method có phải PUT không (để phân biệt với PATCH).
    # `&&` là toán tử AND logic (ngắn mạch: vế trái false thì không chạy vế phải).
    if request.put? && missing_required_put_fields?
      return render json: { error: "PUT requires amount and currency" }, status: :unprocessable_content
    end

    # `@order.update(...)` trả về true nếu lưu thành công, false nếu fail validation (không ném exception).
    return render json: { order: @order }, status: :ok if @order.update(update_order_params)

    # `.errors.full_messages` lấy mảng các câu báo lỗi validation của ActiveRecord.
    render json: { errors: @order.errors.full_messages }, status: :unprocessable_content
  end

  # DELETE /api/v1/orders/:id
  def destroy
    # `.paid?` do `enum :status` trong Order tự sinh ra.
    return render json: { error: "Cannot delete a paid order" }, status: :unprocessable_content if @order.paid?

    # Dấu `!` trong `destroy!` nghĩa là nếu xóa thất bại sẽ ném exception thay vì trả về `false` im lặng.
    @order.destroy!
    render json: { message: "Order deleted successfully" }, status: :ok
  end

  # Mọi method bên dưới `private` chỉ gọi được bên trong class này (Rails không coi chúng là route action).
  private

  def set_order
    # `params.expect(:id)` (Rails 8) bắt buộc `:id` phải tồn tại và là giá trị đơn (không phải Array/Hash).
    @order = Order.find(params.expect(:id))
  # `rescue` đặt thẳng trong thân method (không cần `begin...end`) để bắt lỗi khi `Order.find` không thấy bản ghi.
  rescue ActiveRecord::RecordNotFound
    render json: { error: "Order not found" }, status: :not_found
  end

  # Quy ước Ruby: tên method kết thúc bằng `!` ở controller callback thường mang nghĩa có thể chặn/abort request nếu điều kiện sai.
  def authorize_order_owner!
    # `||` là OR logic: nếu là admin HOẶC chủ sở hữu đơn thì `return` (cho đi tiếp).
    return if Current.user.admin? || @order.user_id == Current.user.id

    render json: { error: "Forbidden" }, status: :forbidden
  end

  # Strong Parameters: `params.permit(...)` chỉ cho phép 2 field `:amount` và `:currency` đi qua,
  # chặn Mass Assignment (tránh user tự gửi thêm `user_id` hay `status: "paid"` để gian lận).
  def create_order_params
    params.permit(:amount, :currency)
  end

  def update_order_params
    params.permit(:amount, :currency)
  end

  # Quy ước Ruby: method kết thúc bằng `?` luôn trả về giá trị boolean (`true`/`false`).
  def missing_required_put_fields?
    update_order_params[:amount].blank? || update_order_params[:currency].blank?
  end
end
