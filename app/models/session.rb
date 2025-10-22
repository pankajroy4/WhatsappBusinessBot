class Session < ApplicationRecord
  include AASM
  belongs_to :tenant

  validates :phone, presence: true

  aasm column: :state do
    state :idle, initial: true
    state :menu

    # Leaves
    state :leave_request

    # Cancel Order
    state :cancel_order_request
    state :cancel_order_date_selected
    state :cancel_order_shift_selected
    state :cancel_order_product_selected
    state :cancel_order_confirmed
    state :cancel_order_quited

    # Order Booking
    state :order_booking_request
    state :order_booking_product_selected
    state :order_booking_quantity_selected
    state :order_booking_date_selected
    state :order_booking_shift_selected
    state :order_booking_confirmed
    state :order_booking_cancelled

    # Order Change
    state :order_change_request
    state :order_change_date_selected
    state :order_change_shift_selected
    state :order_change_product_selected
    state :order_change_quantity_selected
    state :order_change_confirmed
    state :order_change_cancelled

    # ========== Events =============

    # Menu Event(Initial response)
    event :show_menu do
      # transitions from: :any, to: :show_menu   #Needs confirmation.
      # when user reply with menu at any state then we can show menu. Note: We must reset the state before showing menu.
      transitions from: %i[idle menu], to: :menu
    end

    # Order change Events
    event :order_change_request do
      transitions from: %i[idle menu leave_request cancel_order_request order_booking_request], to: :order_change_request
    end

    event :order_change_date_selected do
      transitions from: %i[order_change_request], to: :order_change_date_selected
    end

    event :order_change_shift_selected do
      transitions from: %i[order_change_date_selected], to: :order_change_shift_selected
    end

    event :order_change_product_selected do
      transitions from: %i[order_change_shift_selected], to: :order_change_product_selected
    end

    event :order_change_quantity_selected do
      transitions from: %i[order_change_product_selected], to: :order_change_quantity_selected
    end

    event :order_change_confirmed do
      transitions from: %i[order_change_quantity_selected], to: :order_change_confirmed
    end

    event :order_change_cancelled do
      transitions from: %i[order_change_quantity_selected], to: :order_change_cancelled
    end

    # Order Bookings events
    event :order_booking_request do
      transitions from: %i[idle menu leave_request cancel_order_request order_change_request], to: :order_booking_request
    end

    event :order_booking_product_selected do
      transitions from: %i[order_booking_request], to: :order_booking_product_selected
    end

    event :order_booking_quantity_selected do
      transitions from: %i[order_booking_product_selected], to: :order_booking_quantity_selected
    end

    event :order_booking_date_selected do
      transitions from: %i[order_booking_quantity_selected], to: :order_booking_date_selected
    end

    event :order_booking_shift_selected do
      transitions from: %i[order_booking_date_selected], to: :order_booking_shift_selected
    end

    event :order_booking_confirmed do
      transitions from: %i[order_booking_shift_selected], to: :order_booking_confirmed
    end

    event :order_booking_cancelled do
      transitions from: %i[order_booking_shift_selected], to: :order_booking_cancelled
    end

    # Cancel Order events
    event :cancel_order_request do
      transitions from: %i[menu idle leave_request order_change_request order_booking_request], to: :cancel_order_request
    end

    event :cancel_order_date_selected do
      transitions from: :cancel_order_request, to: :cancel_order_date_selected
    end

    event :cancel_order_shift_selected do
      transitions from: :cancel_order_date_selected, to: :cancel_order_shift_selected
    end

    event :cancel_order_product_selected do
      transitions from: :cancel_order_shift_selected, to: :cancel_order_product_selected
    end

    event :cancel_order_confirmed do
      transitions from: :cancel_order_product_selected, to: :cancel_order_confirmed
    end

    event :cancel_order_quited do
      transitions from: :cancel_order_product_selected, to: :cancel_order_quited
    end

    # Leave Events
    event :leave_request do
      transitions from: %i[menu idle order_booking_request cancel_order_request order_change_request], to: :leave_request
    end

    # Reset Event
    event :reset do
      # transitions from: :any, to: :idle
      transitions from: %i[
        menu

        leave_request

        cancel_order_request
        cancel_order_confirmed
        cancel_order_quited

        order_booking_request
        order_booking_confirmed
        order_booking_cancelled

        order_change_request
        order_change_confirmed
        order_change_cancelled
      ], to: :idle
    end
  end
end
