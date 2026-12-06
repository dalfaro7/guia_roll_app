class TrackGmailSubjectForReservasArcReplies < ActiveRecord::Migration[8.1]
  def change
    add_column :reservas_arc_lead_replies, :gmail_subject, :string
    add_index :reservas_arc_lead_replies, [:lead_id, :gmail_message_id], unique: true,
      where: "gmail_message_id IS NOT NULL", name: "idx_arc_replies_gmail_id"
  end
end
