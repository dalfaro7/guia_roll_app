class CreateReservasArcLeads < ActiveRecord::Migration[8.1]
  def change
    create_table :reservas_arc_leads do |t|
      t.references :owner, foreign_key: { to_table: :users }
      t.references :reservation, foreign_key: { to_table: :reservas_arc_reservations }
      t.string :name, null: false
      t.string :email
      t.string :phone
      t.string :channel, null: false
      t.string :stage, null: false, default: "new"
      t.string :product
      t.date :tour_date
      t.integer :participants
      t.datetime :follow_up_at
      t.string :lost_reason
      t.text :notes
      t.integer :lock_version, null: false, default: 0
      t.timestamps
      t.index [:stage, :follow_up_at]
    end
    add_check_constraint :reservas_arc_leads, "participants IS NULL OR participants > 0",
      name: "reservas_arc_leads_positive_participants"

    create_table :reservas_arc_lead_activities do |t|
      t.references :lead, null: false, foreign_key: { to_table: :reservas_arc_leads }
      t.references :actor, null: false, foreign_key: { to_table: :users }
      t.jsonb :changeset, null: false, default: {}
      t.text :note
      t.timestamps
    end
  end
end
