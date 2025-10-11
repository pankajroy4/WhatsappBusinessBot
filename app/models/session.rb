class Session < ApplicationRecord
  include AASM
  belongs_to :tenant

  validates :phone, presence: true


  aasm column: :state do
    state :idle, initial: true
    state :menu
    state :cancel_order
    state :request_leave
    state :shift_selection
    state :confirm_order
    state :cancel_order_shift_selection
    state :cancel_order_product_selection
    state :cancel_order_confirmation

    event :show_menu do
      transitions from: %i[idle menu], to: :menu
    end

    event :request_cancel_order do
      transitions from: %i[menu idle], to: :cancel_order
    end

    event :select_cancel_order_shift do
      transitions from: :cancel_order, to: :cancel_order_shift_selection
    end

    event :select_cancel_order_product do
      transitions from: :cancel_order_shift_selection, to: :cancel_order_product_selection
    end

    event :select_cancel_order_confirmation do
      transitions from: :cancel_order_product_selection, to: :cancel_order_confirmation
    end

    event :request_leave do
      transitions from: %i[menu idle], to: :request_leave
    end

    event :select_shift do
      transitions from: :menu, to: :shift_selection
    end

    event :confirm_order do
      transitions from: :shift_selection, to: :confirm_order
    end

    event :cancel_order do
      transitions from: :shift_selection, to: :cancel_order
    end

    event :reset do
      transitions from: %i[menu cancel_order request_leave shift_selection confirm_order cancel_order cancel_order_confirmation cancel_order_shift_selection cancel_order_product_selection cancel_order_confirmation], to: :idle
    end
  end
end
