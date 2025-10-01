class Tenant < ApplicationRecord
  has_many :sessions
  has_many :catalogs

  validates :name, :waba_id, :phone_number_id, :access_token, :webhook_verify_token, presence: true
end


