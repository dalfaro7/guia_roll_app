module ReservasArc
  class LegacyImport
    class Conflict < StandardError; end

    KEYS = {
      "reservations" => %w[id],
      "reservation_events" => %w[id],
      "incidents" => %w[id],
      "audit_runs" => %w[id],
      "processed_emails" => %w[mailbox message_id process],
      "execution_logs" => %w[run_key],
      "protocol_versions" => %w[version],
      "mappings" => %w[kind channel external_name]
    }.freeze

    def self.call(source_url:)
      target = ApplicationRecord.connection
      settings = PG::Connection.conninfo_parse(source_url).filter_map do |option|
        [option[:keyword], option[:val]] if option[:val]
      end.to_h
      PG.connect(settings.merge("connect_timeout" => 10)) do |source|
        source.transaction do
          source.exec("SET TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY")
          unless source.exec("SELECT current_database()").getvalue(0, 0) == "reservasarc"
            raise ArgumentError, "La base de origen debe llamarse reservasarc"
          end

          ApplicationRecord.transaction do
            target.execute(Ingest::LOCK_SQL)
            KEYS.to_h do |table, primary_key|
              destination = target.quote_table_name("reservas_arc_#{table}")
              rows = source.exec("SELECT * FROM #{source.quote_ident(table)}")
              target_columns = target.columns("reservas_arc_#{table}").map(&:name)
              unless (rows.fields - target_columns).empty? && (primary_key - rows.fields).empty?
                raise Conflict, "Columnas incompatibles en #{table}"
              end
              types = target.columns("reservas_arc_#{table}").index_by(&:name)
              inserts = 0
              rows.each do |row|
                literals = row.transform_values { |value| target.quote(value) }
                columns = literals.keys.map { |name| target.quote_column_name(name) }
                key_filter = primary_key.map do |name|
                  "#{target.quote_column_name(name)} = #{literals.fetch(name)}"
                end.join(" AND ")
                matches = literals.map do |name, literal|
                  "#{target.quote_column_name(name)} IS NOT DISTINCT FROM CAST(#{literal} AS #{types.fetch(name).sql_type})"
                end.join(" AND ")
                result = target.select_value("SELECT #{matches} FROM #{destination} WHERE #{key_filter}")
                if result.nil?
                  target.execute("INSERT INTO #{destination} (#{columns.join(', ')}) VALUES (#{literals.values.join(', ')})")
                  inserts += 1
                  result = target.select_value("SELECT #{matches} FROM #{destination} WHERE #{key_filter}")
                end
                raise Conflict, "Datos distintos para una clave existente en #{table}" unless result == true
              end
              if primary_key == ["id"] && inserts.positive?
                sequence = target.select_value("SELECT pg_get_serial_sequence(#{target.quote(destination)}, 'id')")
                if sequence
                  next_id = target.select_value("SELECT COALESCE(max(id), 0) + 1 FROM #{destination}").to_i
                  current = target.select_value("SELECT last_value FROM #{sequence}").to_i
                  target.execute("ALTER SEQUENCE #{sequence} RESTART WITH #{[next_id, current + 1].max}")
                end
              end
              [table, { rows: rows.ntuples, inserted: inserts }]
            end
          end
        end
      end
    end
  end
end
