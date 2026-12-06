class AddReservasArcComboAndPrivateTour < ActiveRecord::Migration[8.1]
  PRODUCTS = {
    "Rafting & Waterfall Rappeling" => ["Rafting & Waterfall Rappelling"],
    "Tour Privado" => ["Private Tour (Class II, III & IV)", "Balsa 2&3 or 3&4 PRIVADO", "Balsa PRIVADO"]
  }.freeze

  def up
    PRODUCTS.each do |product, aliases|
      ([product] + aliases).each do |name|
        execute <<~SQL
          INSERT INTO reservas_arc_mappings (kind, channel, external_name, canonical_name)
          VALUES ('tour', '*', #{connection.quote(name)}, #{connection.quote(product)})
          ON CONFLICT (kind, channel, external_name) DO NOTHING
        SQL
      end
    end
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
