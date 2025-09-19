class Tenant < ApplicationRecord
  has_many :sessions

  validates :name, :waba_id, :phone_number_id, :access_token, :webhook_verify_token, presence: true
end


