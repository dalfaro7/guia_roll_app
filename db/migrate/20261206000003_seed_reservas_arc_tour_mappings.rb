class SeedReservasArcTourMappings < ActiveRecord::Migration[8.1]
  PRODUCTS = {
    "Balsa River II & III" => [
      "Balsa II–III", "Balsa II-III", "Balsa 2&3",
      "Balsa River White Water Rafting Class II & III"
    ],
    "Balsa River III & IV" => [
      "Balsa III–IV", "Balsa III-IV", "Balsa 3&4",
      "Balsa River White Water Rafting Class III & IV"
    ],
    "Sarapiqui 3&4" => [
      "Sarapiquí III–IV", "Sarapiqui III-IV", "Sarapiquí IV",
      "Sarapiquí IV Extreme", "Sarapiquí IV (Extreme)",
      "Sarapiqui River White Water Rafting Class IV (Extreme)",
      "Sarapiquí IV (Extreme) / Agenda 3&4"
    ],
    "Sarapiqui PM" => [
      "Sarapiquí PM", "Sarapiquí PM III", "Rio Sarapiqui Class III (Afternoon Tour)"
    ]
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
