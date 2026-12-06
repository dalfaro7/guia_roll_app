class CreateReservasArcGmailAuthorizations < ActiveRecord::Migration[8.1]
  def change
    create_table :reservas_arc_gmail_authorizations do |table|
      table.string :client_id, null: false
      table.text :encrypted_refresh_token, null: false
      table.timestamps
    end
    add_index :reservas_arc_gmail_authorizations, :client_id, unique: true
  end
end
