class Session < ApplicationRecord
  include AASM
  belongs_to :tenant

  validates :phone, presence: true


  aasm column: :state do
    state :idle, initial: true
    state :menu
    state :change_order_wait
    state :request_leave_wait
    state :shift_selection
    state :confirm_order

    event :show_menu do
      transitions from: %i[idle menu], to: :menu
    end

    event :request_change_order do
      transitions from: %i[menu idle], to: :change_order_wait
    end

    event :request_leave do
      transitions from: %i[menu idle], to: :request_leave_wait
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
      transitions from: %i[menu change_order_wait request_leave_wait shift_selection confirm_order cancel_order], to: :idle
    end
  end
end
