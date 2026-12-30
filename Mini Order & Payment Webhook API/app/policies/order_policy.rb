class OrderPolicy < ApplicationPolicy
  def create?
    true
  end

  def show?
    admin_or_owner?
  end

  def update?
    admin_or_owner?
  end

  def destroy?
    user.admin?
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      user.admin? ? scope.all : scope.where(user: user)
    end
  end

  private

  def admin_or_owner?
    user.admin? || record.user_id == user.id
  end
end
