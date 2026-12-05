module Api
  module ReservasArc
    module V1
      class OperationsController < BaseController
        def protocol
          record = ::ReservasArc::ProtocolVersion.find_by(active: true)
          render json: { protocol: record&.slice(:version, :content) }
        end

        def mappings
          rows = ::ReservasArc::Mapping.order(:kind, :channel, :external_name)
          render json: { mappings: page(rows) }
        end

        def check_email
          record = ::ReservasArc::ProcessedEmail.find_by(email_key)
          render json: { processed: record.present?, reservation_id: record&.reservation_id }
        end

        def mark_email
          reservation_id = params[:reservation_id].present? ? reservation.id : nil
          model = ::ReservasArc::ProcessedEmail
          record = model.create_or_find_by!(email_key) { |row| row.reservation_id = reservation_id }
          raise ::ReservasArc::Ingest::Conflict if record.reservation_id != reservation_id

          render json: { processed: true, reservation_id: record.reservation_id }
        end

        def record_event
          key = { kind: enum!(:kind, %w[change cancellation communication verification]), event_key: string!(:event_key) }
          occurred_at = Time.iso8601(string!(:occurred_at)).round(6)
          payload = object!(:payload)
          event = reservation.events.create_or_find_by!(key) do |row|
            row.occurred_at = occurred_at
            row.actor = "jarvis"
            row.payload = payload
          end
          raise ::ReservasArc::Ingest::Conflict unless event.occurred_at == occurred_at && event.payload == payload

          render json: { id: event.id }
        end

        def incidents
          scope = ::ReservasArc::Incident.where(status: "open").order(updated_at: :desc, id: :desc)
          render json: { incidents: page(scope) }
        end

        def record_incident
          priority = enum!(:priority, %w[critical high medium low])
          details = object!(:details)
          key = { reservation_id: reservation.id, incident_key: string!(:incident_key) }
          model = ::ReservasArc::Incident
          incident = model.create_or_find_by!(key) do |row|
            row.priority = priority
            row.details = details
          end
          incident.with_lock do
            if incident.priority != priority || incident.details != details
              incident.update!(priority: priority, details: details, status: "open", evidence: nil)
            end
          end
          render json: incident.slice(:id, :status)
        end

        def resolve_incident
          evidence = object!(:evidence)
          raise ArgumentError if evidence.empty?

          incident = ::ReservasArc::Incident.find(params[:id])
          incident.with_lock do
            if incident.status == "resolved" && incident.evidence != evidence
              raise ::ReservasArc::Ingest::Conflict
            end
            incident.update!(status: "resolved", evidence: evidence)
          end
          render json: incident.slice(:id, :status)
        end

        def record_audit
          day = Date.iso8601(string!(:tour_date))
          summary = object!(:summary)
          audit = ::ReservasArc::AuditRun.create_or_find_by!(run_key: string!(:run_key)) do |row|
            row.tour_date = day
            row.summary = summary
          end
          raise ::ReservasArc::Ingest::Conflict unless audit.tour_date == day && audit.summary == summary

          render json: { id: audit.id }
        end

        def record_execution
          process = string!(:process)
          status = enum!(:status, %w[success partial failed])
          details = object!(:details)
          run = ::ReservasArc::ExecutionLog.create_or_find_by!(run_key: string!(:run_key)) do |row|
            row.process = process
            row.status = status
            row.details = details
          end
          run.with_lock do
            raise ::ReservasArc::Ingest::Conflict if run.process != process

            run.update!(status: status, details: details)
          end
          render json: { run_key: run.run_key }
        end

        private

        def reservation
          ::ReservasArc::Reservation.find(params.require(:reservation_id))
        end

        def email_key
          { mailbox: string!(:mailbox), message_id: string!(:message_id), process: string!(:process) }
        end

        def string!(key)
          value = params[key]
          raise ArgumentError unless value.is_a?(String) && value.present?

          value
        end

        def enum!(key, choices)
          value = string!(key)
          raise ArgumentError unless choices.include?(value)

          value
        end

        def object!(key)
          value = params[key]
          raise ArgumentError unless value.is_a?(ActionController::Parameters)

          value.to_unsafe_h
        end
      end
    end
  end
end
