class MarkPartialGmailReplyBodies < ActiveRecord::Migration[8.1]
  def change
    add_column :reservas_arc_lead_replies, :gmail_body_truncated, :boolean, default: false, null: false
  end
end
