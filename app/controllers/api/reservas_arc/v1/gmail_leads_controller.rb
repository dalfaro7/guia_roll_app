module Api
  module ReservasArc
    module V1
      class GmailLeadsController < BaseController
        MAILBOX = "arenalrafting@gmail.com"
        FORM_SUBJECT = 'New message from "ARENAL RAFTING 4.0"'

        def show
          message = ::ReservasArc::LeadMessage.find_by!(mailbox: MAILBOX, message_id: gmail_id!(:message_id))
          render json: result(message)
        end

        def create
          message_id = gmail_id!(:message_id)
          thread_id = gmail_id!(:thread_id)
          received_at = Time.iso8601(required_text!(:received_at))
          sender = required_text!(:sender_email).downcase
          raise ArgumentError unless URI::MailTo::EMAIL_REGEXP.match?(sender)
          subject = params[:subject].to_s.strip.first(500)
          summary = required_text!(:summary).first(4_000)

          message = ::ReservasArc::LeadMessage.transaction do
            connection = ::ReservasArc::LeadMessage.connection
            connection.execute("SELECT pg_advisory_xact_lock(hashtextextended(#{connection.quote("reservasarc-gmail:#{thread_id}")}, 0))")
            existing = ::ReservasArc::LeadMessage.find_by(mailbox: MAILBOX, message_id: message_id)
            if existing
              raise ::ReservasArc::Ingest::Conflict if existing.thread_id != thread_id
              existing.update!(summary: summary) if existing.summary.blank?

              next existing
            end

            form = sender == MAILBOX && subject == FORM_SUBJECT
            raise ArgumentError if sender == MAILBOX && !form
            fields = contact_fields(sender, form)
            lead = ::ReservasArc::Lead.find_or_create_by!(gmail_mailbox: MAILBOX, gmail_thread_id: thread_id) do |record|
              record.assign_attributes(fields.merge(channel: form ? "website" : "email", notes: summary))
            end
            ::ReservasArc::LeadMessage.create!(lead: lead, mailbox: MAILBOX, message_id: message_id,
              thread_id: thread_id, subject: subject.presence, summary: summary, received_at: received_at)
          end
          render json: result(message)
        rescue ActiveRecord::RecordNotUnique
          existing = ::ReservasArc::LeadMessage.find_by!(mailbox: MAILBOX, message_id: message_id)
          raise ::ReservasArc::Ingest::Conflict if existing.thread_id != thread_id
          existing.update!(summary: summary) if existing.summary.blank?

          render json: result(existing)
        end

        private

        def gmail_id!(key)
          value = required_text!(key)
          raise ArgumentError unless /\A[0-9a-fA-F]{1,64}\z/.match?(value)

          value.downcase
        end

        def required_text!(key)
          value = params[key]
          raise ArgumentError unless value.is_a?(String) && value.strip.present?

          value.strip
        end

        def contact_fields(sender, form)
          email = form ? required_text!(:contact_email).downcase : sender
          raise ArgumentError unless URI::MailTo::EMAIL_REGEXP.match?(email)

          name = form ? required_text!(:contact_name) : params[:contact_name].to_s.strip.presence || email
          { name: name.first(255), email: email, phone: (params[:contact_phone].to_s.strip.first(40).presence if form) }
        end

        def result(message)
          { lead_id: message.lead_id, message_id: message.message_id,
            thread_id: message.thread_id, channel: message.lead.channel }
        end
      end
    end
  end
end
