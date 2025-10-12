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
    state :cancel_order_shift_selection
    state :cancel_order_product_selection
    state :cancel_order_confirmation
    
    # Order Booking
    state :order_booking_request
    state :order_booking_product_selected
    state :order_booking_quantity_selected
    state :order_booking_date_selected
    state :order_booking_shift_selected
    state :order_booking_confirmed
    state :order_booking_cancelled
    
    # Change Order
    state :order_change_request

    # ========== Events =============

    # Menu Event(Initial response)
    event :show_menu do
      transitions from: %i[idle menu], to: :menu
    end

    # Order change Events
    event :order_change_request do 
      transitions from: %i[idle menu], to: :order_change_request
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

    event :order_booking_concelled do 
      transitions from: %i[order_booking_shift_selected], to: :order_booking_concelled
    end

    # Cancel Order events
    event :cancel_order_request do
      transitions from: %i[menu idle leave_request order_change_request order_booking_request], to: :cancel_order_request
    end

    event :select_cancel_order_shift do
      transitions from: :cancel_order_request, to: :cancel_order_shift_selection
    end

    event :select_cancel_order_product do
      transitions from: :cancel_order_shift_selection, to: :cancel_order_product_selection
    end

    event :select_cancel_order_confirmation do
      transitions from: :cancel_order_product_selection, to: :cancel_order_confirmation
    end

    # Leave Events
    event :leave_request do
      transitions from: %i[menu idle order_booking_request cancel_order_request order_change_request], to: :leave_request
    end

    # Reset Event
    event :reset do
      transitions from: %i[
        menu

        leave_request

        cancel_order_confirmation
        cancel_order_shift_selection
        cancel_order_product_selection
        cancel_order_confirmation

        order_booking_confirmed
        order_booking_concelled
      ], to: :idle
    end
  end
end
