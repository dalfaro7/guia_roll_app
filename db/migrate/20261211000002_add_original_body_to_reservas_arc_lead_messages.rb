class AddOriginalBodyToReservasArcLeadMessages < ActiveRecord::Migration[8.1]
  def change
    add_column :reservas_arc_lead_messages, :original_body, :text
    add_column :reservas_arc_lead_messages, :original_body_truncated, :boolean, default: false, null: false
  end
end
