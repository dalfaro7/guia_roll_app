module ReservasArc
  class Ingest
    class Conflict < StandardError; end

    LOCK_SQL = "SELECT pg_advisory_xact_lock(426874195)"
    FIELDS = %i[commercial_origin origin_reference peek_voucher agenda_reference customer_name email
                email_type phone language tour_date tour_time participants tour pickup_place pickup_time
                booked_at amount currency notes commercial_status verification_status].freeze

    def self.call(channel:, reference:, event_key:, attributes:)
      unless %w[PEEK VIATOR GYG].include?(channel) &&
             [reference, event_key].all? { |value| value.is_a?(String) && value.present? }
        raise ArgumentError
      end

      reference = reference.strip
      data = attributes.compact_blank
      data.reject! { |field, value| value == "UNKNOWN" && field == "commercial_origin" }
      Reservation.transaction do
        Reservation.connection.execute(LOCK_SQL)
        candidates = Reservation.where(channel: channel, reference: reference)
        voucher = data["peek_voucher"] || (reference if channel == "PEEK")
        origin = data["commercial_origin"] || (channel if %w[VIATOR GYG].include?(channel))
        origin_reference = data["origin_reference"] || (reference if %w[VIATOR GYG].include?(channel))
        data["peek_voucher"] ||= voucher if voucher.present?
        data["commercial_origin"] ||= origin if origin.present?
        data["origin_reference"] ||= origin_reference if origin_reference.present?
        candidates = candidates.or(Reservation.where(peek_voucher: voucher)).or(
          Reservation.where(channel: "PEEK", reference: voucher)
        ) if voucher.present?
        if origin.present? && origin_reference.present?
          candidates = candidates.or(Reservation.where(commercial_origin: origin, origin_reference: origin_reference))
          candidates = candidates.or(Reservation.where(channel: origin, reference: origin_reference)) if %w[VIATOR GYG].include?(origin)
        end
        if data["agenda_reference"].present?
          candidates = candidates.or(Reservation.where(agenda_reference: data["agenda_reference"]))
        end
        candidates = candidates.limit(2).to_a
        raise Conflict if candidates.size > 1

        reservation = candidates.first || Reservation.new(channel: channel, reference: reference)
        incoming = data.as_json
        existing = reservation.events.find_by(kind: "change", event_key: event_key) if reservation.persisted?
        if existing
          original = existing.payload["request"]
          raise Conflict if original && original != incoming
          next reservation
        end

        if reservation.persisted?
          %w[origin_reference peek_voucher agenda_reference commercial_origin].each do |field|
            prior = reservation[field]
            raise Conflict if data[field].present? && prior.present? && prior != "UNKNOWN" && prior != data[field]
          end
        end

        data["source_values"] = reservation.source_values.deep_merge(data["source_values"]) if data["source_values"]
        before = reservation.attributes.slice(*data.keys)
        reservation.update!(data)
        reservation.events.create!(kind: "change", event_key: event_key, occurred_at: Time.current,
          actor: "jarvis", payload: { before: before, after: reservation.attributes.slice(*data.keys), request: incoming })
        reservation
      end
    end
  end
end
