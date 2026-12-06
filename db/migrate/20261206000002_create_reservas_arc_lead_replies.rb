class CreateReservasArcLeadReplies < ActiveRecord::Migration[8.1]
  def change
    create_table :reservas_arc_lead_replies do |table|
      table.references :lead, null: false, foreign_key: { to_table: :reservas_arc_leads }
      table.references :actor, foreign_key: { to_table: :users }
      table.string :status, null: false, default: "draft"
      table.text :body
      table.string :recipient
      table.string :gmail_message_id
      table.datetime :sent_at
      table.timestamps
    end
    add_index :reservas_arc_lead_replies, :lead_id, unique: true,
      where: "status <> 'sent'", name: "index_reservas_arc_lead_replies_on_open_lead"
  end
end
