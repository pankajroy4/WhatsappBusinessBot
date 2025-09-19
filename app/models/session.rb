class Session < ApplicationRecord
  belongs_to :tenant

  validates :phone, presence: true
end
