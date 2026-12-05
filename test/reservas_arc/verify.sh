set -euo pipefail
export PATH="$(pg_config --bindir):$PATH"
cd "$(dirname "$0")/../.."
scratch=$(mktemp -d)
cleanup() {
  if [ -n "${rails_pid:-}" ]; then
    kill "$rails_pid" 2>/dev/null || true
    wait "$rails_pid" 2>/dev/null || true
  fi
  pg_ctl -D "$scratch/data" -m immediate stop >/dev/null 2>&1 || true
  rm -rf -- "$scratch"
}
trap cleanup EXIT
initdb -A trust -D "$scratch/data" > /dev/null
pg_ctl -D "$scratch/data" -o "-h 127.0.0.1 -p 55472 -k $scratch" -l "$scratch/postgres.log" start >/dev/null
export PGHOST=127.0.0.1 PGPORT=55472
createdb reservasarc
createdb guia_roll_arc_test
export RAILS_ENV=test DATABASE_URL="postgresql://127.0.0.1:55472/guia_roll_arc_test"
export RESERVAS_ARC_LEGACY_DATABASE_URL="postgresql://127.0.0.1:55472/reservasarc"
export RESERVAS_ARC_JARVIS_TOKEN="fixture-token"
psql -X -q -v ON_ERROR_STOP=1 reservasarc -f test/reservas_arc/legacy_schema.sql
psql -X -q -v ON_ERROR_STOP=1 reservasarc <<'SQL'
ALTER TABLE reservations ADD COLUMN commercial_origin text, ADD COLUMN origin_reference text, ADD COLUMN peek_voucher text;
INSERT INTO reservations(id,channel,reference,commercial_origin,origin_reference,peek_voucher,agenda_reference,customer_name,amount,pickup_time,tour_date,source_values) OVERRIDING SYSTEM VALUE
VALUES (42,'VIATOR','V-42','VIATOR','V-42','P-42','A-42','Prueba',12.35,'06:14:55.424242','2026-12-06','{"proof":12345678901234567890.123456789}');
INSERT INTO reservation_events(reservation_id,kind,event_key,occurred_at,actor,payload) VALUES
 (42,'change','legacy:create',now(),'legacy','{"before":{},"after":{"customer_name":"Prueba"}}'),
 (42,'communication','legacy:email',now(),'legacy','{"sent":false}'),
 (42,'cancellation','legacy:cancel',now(),'legacy','{}');
INSERT INTO incidents(reservation_id,incident_key,priority,details) VALUES (42,'pickup','high','{}');
INSERT INTO audit_runs(run_key,tour_date,summary) VALUES ('audit-1','2026-12-06','{}');
INSERT INTO processed_emails(mailbox,message_id,process,reservation_id) VALUES ('test','msg','creation',42);
INSERT INTO execution_logs(run_key,process,status,details) VALUES ('run-1','creation','success','{}');
INSERT INTO protocol_versions(version,content,active) VALUES ('1.2','prueba',true);
INSERT INTO mappings(kind,channel,external_name,canonical_name) VALUES ('tour','PEEK','P','Tour');
SQL
bundle exec rails db:schema:load
bundle exec rails db:migrate
bundle exec rails runner test/reservas_arc/verify.rb

bundle exec rails server -b 127.0.0.1 -p 55474 -P "$scratch/puma.pid" >"$scratch/puma.log" 2>&1 &
rails_pid=$!
for attempt in $(seq 1 60); do
  if status=$(curl -sS -o /dev/null -w '%{http_code}' http://127.0.0.1:55474/api/reservasarc/v1/protocol 2>/dev/null) && [ "$status" = 401 ]; then
    break
  fi
  if [ "$attempt" = 60 ] || ! kill -0 "$rails_pid" 2>/dev/null; then
    cat "$scratch/puma.log"
    exit 1
  fi
  sleep 1
done
ruby test/reservas_arc/verify_http.rb
