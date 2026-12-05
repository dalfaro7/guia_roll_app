require "json"
require "net/http"
require "uri"

class JarvisTestClient
  def request(method, path, data = nil, expected: "200", authenticate: true)
    uri = URI("http://127.0.0.1:55474/api/reservasarc/v1/#{path}")
    uri.query = URI.encode_www_form(data) if method == Net::HTTP::Get && data
    request = method.new(uri)
    request["Authorization"] = "Bearer fixture-token" if authenticate
    if data && method != Net::HTTP::Get
      request["Content-Type"] = "application/json"
      request.body = JSON.generate(data)
    end
    response = Net::HTTP.start(uri.host, uri.port, nil) { |http| http.request(request) }
    raise "#{request.method} #{path} returned #{response.code}, expected #{expected}" unless response.code == expected

    response.body.empty? ? nil : JSON.parse(response.body)
  end
end

client = JarvisTestClient.new
get = Net::HTTP::Get
post = Net::HTTP::Post
patch = Net::HTTP::Patch
client.request(get, "protocol", expected: "401", authenticate: false)
raise unless client.request(get, "protocol").dig("protocol", "version") == "1.2"
raise unless client.request(get, "mappings")["mappings"].one?
raise unless client.request(get, "reservations", { reference: "P-42" })["reservations"].first["id"] == 42
raise unless client.request(get, "reservations", { channel: "VIATOR", reference: "V-42" })["reservations"].first["id"] == 42
raise unless client.request(get, "reservations", { tour_date: "2026-12-06" })["reservations"].one?
raise unless client.request(get, "reservations/42")["id"] == 42
reservation = { event_key: "jarvis:http", reservation: { channel: "PEEK", reference: "P-42", participants: 5 } }
2.times { raise unless client.request(post, "reservations", reservation)["id"] == 42 }

event = { kind: "verification", event_key: "verify:http", occurred_at: "2026-12-05T15:58:00-06:00",
          payload: { sources: { agenda: true, peek: true } } }
saved = client.request(post, "reservations/42/events", event)
raise unless client.request(post, "reservations/42/events", event) == saved
client.request(post, "reservations/42/events", event.merge(payload: {}), expected: "409")
history = client.request(get, "reservations/42/history").fetch("events")
raise unless history.count { |row| row["id"] == saved["id"] } == 1

email = { mailbox: "test", message_id: "jarvis-http", process: "verification" }
raise if client.request(get, "processed_emails", email)["processed"]
2.times { raise unless client.request(post, "processed_emails", email.merge(reservation_id: 42))["processed"] }
raise unless client.request(get, "processed_emails", email)["reservation_id"] == 42
client.request(post, "processed_emails", email, expected: "409")

incident = { reservation_id: 42, incident_key: "http-pickup", priority: "high", details: { mismatch: true } }
created = client.request(post, "incidents", incident)
raise unless client.request(post, "incidents", incident) == created
raise unless client.request(get, "incidents")["incidents"].any? { |row| row["id"] == created["id"] }
resolved = client.request(patch, "incidents/#{created['id']}/resolve", { evidence: { confirmed: true } })
raise unless resolved["status"] == "resolved"
raise unless client.request(post, "incidents", incident) == resolved
raise if client.request(get, "incidents")["incidents"].any? { |row| row["id"] == created["id"] }

audit = { run_key: "audit:http", tour_date: "2026-12-06", summary: { matched: 1 } }
audit_result = client.request(post, "audits", audit)
raise unless client.request(post, "audits", audit) == audit_result
client.request(post, "audits", audit.merge(summary: {}), expected: "409")
execution = { run_key: "execution:http", process: "audit", status: "partial", details: {} }
raise unless client.request(post, "executions", execution)["run_key"] == execution[:run_key]
client.request(post, "executions", execution.merge(status: "success"))
client.request(post, "executions", execution.merge(process: "creation"), expected: "409")
puts "Jarvis contract verified over HTTP with Puma and isolated PostgreSQL."
