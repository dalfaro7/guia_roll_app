class CreateReservasArcAgencies < ActiveRecord::Migration[8.1]
  def change
    create_table :reservas_arc_agencies do |t|
      t.string :name, null: false
      t.timestamps
    end
    add_index :reservas_arc_agencies, "lower(name)", unique: true, name: "index_reservas_arc_agencies_on_lower_name"

    create_table :reservas_arc_agency_contacts do |t|
      t.references :agency, null: false, foreign_key: { to_table: :reservas_arc_agencies }
      t.string :name, null: false
      t.string :email
      t.string :phone
      t.timestamps
    end
    add_index :reservas_arc_agency_contacts, [:agency_id, :email], unique: true,
      name: "index_reservas_arc_agency_contacts_on_agency_and_email"

    add_reference :reservas_arc_leads, :agency, foreign_key: { to_table: :reservas_arc_agencies }
  end
end
