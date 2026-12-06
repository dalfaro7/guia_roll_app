module ReservasArc
  class Mapping < ApplicationRecord
    self.table_name = "reservas_arc_mappings"

    # A source-specific equivalence takes precedence over a shared alias.
    TOUR_PRODUCT = Arel.sql(<<~SQL.squish)
      (SELECT mapping.canonical_name
       FROM reservas_arc_mappings AS mapping
       WHERE mapping.kind = 'tour'
         AND mapping.channel IN ('*', reservas_arc_reservations.channel)
         AND LOWER(BTRIM(mapping.external_name)) = LOWER(BTRIM(reservas_arc_reservations.tour))
       ORDER BY (mapping.channel = reservas_arc_reservations.channel) DESC, mapping.external_name
       LIMIT 1)
    SQL
  end
end
