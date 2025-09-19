class CreateTenants < ActiveRecord::Migration[8.0]
  def change
    create_table :tenants do |t|
      t.string :name
      t.string :waba_id
      t.string :phone_number_id
      t.string :access_token
      t.string :webhook_verify_token

      t.timestamps
    end
  end
end
