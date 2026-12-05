BEGIN;
CREATE TABLE IF NOT EXISTS reservations (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 channel text NOT NULL CHECK(channel IN ('PEEK','VIATOR','GYG')),
 reference text NOT NULL CHECK(length(reference)>0),
 agenda_reference text, customer_name text, email text, email_type text, phone text, language text,
 tour_date date, tour_time time, participants integer CHECK(participants>0),
 tour text, pickup_place text, pickup_time time, booked_at timestamptz,
 amount numeric(14,2) CHECK(amount>=0), currency text, notes text,
 commercial_status text NOT NULL DEFAULT 'unknown',
 verification_status text NOT NULL DEFAULT 'pending',
 source_values jsonb NOT NULL DEFAULT '{}',
 created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(channel,reference)
);
CREATE INDEX IF NOT EXISTS reservations_tour_date_idx ON reservations(tour_date);
CREATE TABLE IF NOT EXISTS reservation_events (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 reservation_id bigint NOT NULL REFERENCES reservations(id),
 kind text NOT NULL CHECK(kind IN ('change','cancellation','communication','verification')),
 event_key text NOT NULL, occurred_at timestamptz NOT NULL,
 actor text NOT NULL, payload jsonb NOT NULL, recorded_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(reservation_id,kind,event_key)
);
CREATE TABLE IF NOT EXISTS incidents (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 reservation_id bigint NOT NULL REFERENCES reservations(id),
 incident_key text NOT NULL, priority text NOT NULL CHECK(priority IN ('critical','high','medium','low')),
 details jsonb NOT NULL, status text NOT NULL DEFAULT 'open' CHECK(status IN ('open','resolved')),
 evidence jsonb, updated_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(reservation_id,incident_key)
);
CREATE TABLE IF NOT EXISTS audit_runs (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 run_key text UNIQUE NOT NULL, tour_date date NOT NULL, summary jsonb NOT NULL,
 recorded_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS processed_emails (
 mailbox text NOT NULL, message_id text NOT NULL, process text NOT NULL,
 reservation_id bigint REFERENCES reservations(id), recorded_at timestamptz NOT NULL DEFAULT now(),
 PRIMARY KEY(mailbox,message_id,process)
);
CREATE TABLE IF NOT EXISTS execution_logs (
 run_key text PRIMARY KEY, process text NOT NULL, status text NOT NULL,
 details jsonb NOT NULL, recorded_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS protocol_versions (
 version text PRIMARY KEY, content text NOT NULL, active boolean NOT NULL DEFAULT false,
 created_at timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX IF NOT EXISTS protocol_one_active ON protocol_versions(active) WHERE active;
CREATE TABLE IF NOT EXISTS mappings (
 kind text NOT NULL CHECK(kind IN ('tour','pickup')), channel text NOT NULL,
 external_name text NOT NULL, canonical_name text NOT NULL,
 PRIMARY KEY(kind,channel,external_name)
);
COMMIT;
