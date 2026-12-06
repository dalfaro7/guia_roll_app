class AddReservasArcGmailIntake < ActiveRecord::Migration[8.1]
  def change
    add_column :reservas_arc_leads, :gmail_mailbox, :string
    add_column :reservas_arc_leads, :gmail_thread_id, :string
    add_index :reservas_arc_leads, [:gmail_mailbox, :gmail_thread_id], unique: true, name: "idx_arc_leads_gmail_thread"

    create_table :reservas_arc_lead_messages do |t|
      t.references :lead, null: false, foreign_key: { to_table: :reservas_arc_leads }
      t.string :mailbox, null: false
      t.string :message_id, null: false
      t.string :thread_id, null: false
      t.string :subject
      t.text :summary
      t.datetime :received_at, null: false
      t.timestamps
      t.index [:mailbox, :message_id], unique: true, name: "idx_arc_lead_messages_gmail_id"
    end
  end
end
