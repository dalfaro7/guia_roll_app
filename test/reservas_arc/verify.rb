url = ENV.fetch("RESERVAS_ARC_LEGACY_DATABASE_URL")
importer = ReservasArc::LegacyImport
first = importer.call(source_url: url)
second = importer.call(source_url: url)
raise first.inspect unless first.size == 8 && first.values.sum { |r| r[:inserted] } == 10
raise second.inspect unless second.values.all? { |r| r[:inserted].zero? }
db = ApplicationRecord.connection
raise "lost precision" unless db.select_value("SELECT source_values->>'proof' FROM reservas_arc_reservations WHERE id=42") == "12345678901234567890.123456789"

PG.connect(url) do |source|
  source.exec("INSERT INTO reservations (channel,reference) VALUES ('PEEK','P-NEW')")
  source.exec("UPDATE reservation_events SET actor='different' WHERE id=1")
end
begin
  importer.call(source_url: url)
  raise "expected conflict"
rescue importer::Conflict
  raise "partial import committed" if ReservasArc::Reservation.exists?(reference: "P-NEW")
end

api = ActionDispatch::Integration::Session.new(Rails.application)
headers = { "Authorization" => "Bearer fixture-token" }
api.get("/api/reservasarc/v1/reservations")
raise api.response.status.inspect unless api.response.status == 401
api.get("/api/reservasarc/v1/reservations", params: { reference: "missing" }, headers: headers)
raise api.response.body unless api.response.parsed_body == { "reservations" => [] }
api.get("/api/reservasarc/v1/reservations/42/history", headers: headers)
raise api.response.body unless api.response.parsed_body.fetch("events").size == 3
payload = { event_key: "jarvis:42", reservation: { channel: "PEEK", reference: "P-42", participants: 4 } }
2.times do
  api.post("/api/reservasarc/v1/reservations", params: payload, headers: headers, as: :json)
  raise api.response.body unless api.response.status == 200 && api.response.parsed_body["id"] == 42
end
raise "duplicate" unless ReservasArc::Reservation.count == 1 && ReservasArc::ReservationEvent.count == 4
payload[:reservation][:participants] = 5
api.post("/api/reservasarc/v1/reservations", params: payload, headers: headers, as: :json)
raise api.response.body unless api.response.status == 409 && ReservasArc::Reservation.find(42).participants == 4
payload = { event_key: "jarvis:new", reservation: { channel: "PEEK", reference: "P-43" } }
api.post("/api/reservasarc/v1/reservations", params: payload, headers: headers, as: :json)
raise api.response.body unless api.response.status == 200 && api.response.parsed_body["id"] > 42
puts "Verified import, repeat, conflict rollback, exact evidence, API authentication, search, history, cross-reference linking and idempotency."
