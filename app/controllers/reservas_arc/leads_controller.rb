module ReservasArc
  class LeadsController < ApplicationController
    before_action :require_admin!
    before_action :set_lead, only: [:show, :edit, :update, :prepare_reply, :send_reply, :sync_gmail]
    before_action :load_owners, only: [:new, :create, :edit, :update]

    def index
      @stage = params[:stage].presence_in(Lead::STAGES.keys)
      @channel = params[:channel].presence_in(Lead::CHANNELS.keys)
      @query = params[:q].to_s.strip
      @page = params.fetch(:page, 1).to_i.clamp(1, 2_000)
      scope = Lead.includes(:owner).order(Arel.sql("follow_up_at ASC NULLS LAST"), id: :desc)
      scope = scope.where(stage: @stage) if @stage
      scope = scope.where(channel: @channel) if @channel
      if @query.present?
        query = "%#{Lead.sanitize_sql_like(@query)}%"
        scope = scope.where("name ILIKE :query OR email ILIKE :query OR product ILIKE :query", query: query)
      end
      @leads = scope.offset((@page - 1) * 30).limit(31).to_a
    end

    def show
      @activities = @lead.activities.includes(:actor).order(created_at: :desc, id: :desc).limit(30)
      @messages = @lead.messages.order(received_at: :desc, id: :desc).limit(30)
      @reply = @lead.replies.where.not(status: "sent").first
      @draft_sources = KnowledgeVersion.includes(:source).where(id: @reply&.knowledge_version_ids || []).order(:id)
      @sent_replies = @lead.replies.where(status: "sent").includes(:actor).order(sent_at: :desc, id: :desc).limit(30)
    end

    def prepare_reply
      unless @lead.messages.exists?
        return redirect_to reservas_arc_lead_path(@lead), alert: "Este lead no tiene un hilo de Gmail."
      end

      if params[:suggest] == "1"
        messages = @lead.messages.order(received_at: :desc, id: :desc).limit(5).to_a
        sources = KnowledgeContext.for(lead: @lead, messages: messages)
        suggestion = conversation.suggest(messages, language: params[:original_language].to_s.strip, sources: sources)
      end
      @lead.with_lock do
        reply = @lead.replies.where.not(status: "sent").first_or_initialize
        if reply.status == "draft"
          if suggestion
            reply.body = suggestion
            reply.knowledge_version_ids = sources.map { |item| item.fetch(:version).id }
          end
          reply.save!
        end
      end
      redirect_to reservas_arc_lead_path(@lead, anchor: "conversation")
    rescue LeadConversation::Error
      redirect_to reservas_arc_lead_path(@lead, anchor: "conversation"), alert: "No se pudo generar el borrador."
    end

    def send_reply
      reply = @lead.replies.find(params[:reply_id])
      return reply_status(reply) unless reply.status == "draft"

      body = params[:gmail_reply_body].to_s.strip
      unless body.present? && body.length <= 10_000
        return redirect_to reservas_arc_lead_path(@lead, anchor: "conversation"), alert: "Escribe una respuesta de hasta 10 000 caracteres."
      end

      source = @lead.messages.order(received_at: :desc, id: :desc).first
      recipient, payload = conversation.prepare(@lead, source, body)
      claimed = @lead.with_lock do
        next false unless reply.reload.status == "draft"
        reply.update!(status: "sending", body: body, recipient: recipient, actor: current_user)
      end
      return reply_status(reply) unless claimed

      gmail_id = conversation.deliver(payload)
      @lead.with_lock do
        first_response = !@lead.replies.where(status: "sent").exists?
        reply.update!(status: "sent", gmail_message_id: gmail_id, sent_at: Time.current)
        @lead.record_first_response! if first_response
      end
      reply_status(reply)
    rescue LeadConversation::Error
      if claimed
        reply.update!(status: "uncertain")
        reply_status(reply)
      else
        redirect_to reservas_arc_lead_path(@lead, anchor: "conversation"), alert: "Gmail no pudo verificar el buzón, el hilo o el destinatario. La respuesta sigue en borrador."
      end
    end

    def sync_gmail
      received, sent = conversation.thread_messages(@lead)
      received_count = 0
      sent_count = @lead.with_lock do
        received_count = import_received_messages(received)
        next if @lead.replies.where(status: %w[sending uncertain]).exists?

        registered = @lead.replies.where(gmail_message_id: sent.pluck(:gmail_message_id)).index_by(&:gmail_message_id)
        first_response = !@lead.replies.where(status: "sent").exists?
        updated = sent.count do |message|
          gmail_id = message.fetch(:gmail_message_id)
          existing = registered[gmail_id]
          if existing
            next false unless existing.imported_from_gmail? && existing.body.blank? && message[:body].present?

            existing.update!(body: message[:body], gmail_body_truncated: message[:gmail_body_truncated])
          else
            registered[gmail_id] = @lead.replies.create!(message)
          end
        end
        @lead.record_first_response! if first_response && updated.positive?
        updated
      end
      path = reservas_arc_lead_path(@lead, anchor: "conversation")
      if sent_count.nil?
        gmail_sync_response(path, alert: "Hay un envío pendiente de confirmación. Revisa el hilo en Gmail.",
          updated: received_count.positive?)
      else
        updated = received_count.positive? || sent_count.positive?
        notice = updated ? "Gmail actualizado. Recibidos: #{received_count}. Enviados: #{sent_count}." : "La conversación ya está al día."
        gmail_sync_response(path, notice: notice, updated: updated)
      end
    rescue LeadConversation::Error
      gmail_sync_response(reservas_arc_lead_path(@lead, anchor: "conversation"),
        alert: "No se pudo verificar el hilo de Gmail.")
    end

    def new
      @lead = Lead.new(channel: "email")
    end

    def create
      @lead = Lead.new(lead_params)
      persist_lead(:new)
    end

    def edit
    end

    def update
      @lead.assign_attributes(lead_params)
      persist_lead(:edit)
    rescue ActiveRecord::StaleObjectError
      redirect_to edit_reservas_arc_lead_path(@lead),
        alert: "Este lead cambió mientras lo editabas. Revisa la versión actual antes de volver a guardar."
    end

    private

    def import_received_messages(messages)
      imported_ids = @lead.messages.where.not(original_body: nil).pluck(:message_id).to_set
      messages.reject { |message| imported_ids.include?(message.fetch(:message_id)) }.count do |message|
        inserted = @lead.messages.insert_all([message], unique_by: :idx_arc_lead_messages_gmail_id)
        next true if inserted.rows.any?

        # Jarvis can register the same Gmail message first, with a summary.
        @lead.messages.where(mailbox: message.fetch(:mailbox), message_id: message.fetch(:message_id),
          thread_id: message.fetch(:thread_id), original_body: nil).update_all(
            original_body: message.fetch(:original_body), original_body_truncated: message.fetch(:original_body_truncated),
            updated_at: Time.current
          ).positive?
      end
    end

    def gmail_sync_response(path, notice: nil, alert: nil, updated: false)
      respond_to do |format|
        format.html { redirect_to path, notice: notice, alert: alert, status: :see_other }
        format.json do
          result = { status: alert || notice, stage: Lead::STAGES.fetch(@lead.stage) }
          if updated
            messages = @lead.messages.order(received_at: :desc, id: :desc).limit(30)
            replies = @lead.replies.where(status: "sent").includes(:actor).order(sent_at: :desc, id: :desc).limit(30)
            result[:messages_html] = render_to_string(partial: "conversation_messages", formats: [:html],
              locals: { messages: messages, sent_replies: replies })
          end
          render json: result
        end
      end
    end

    def conversation
      @conversation ||= LeadConversation.new
    end

    def reply_status(reply)
      path = reservas_arc_lead_path(@lead, anchor: "conversation")
      if reply.status == "sent"
        redirect_to path, notice: "Respuesta guardada en el hilo de Gmail."
      else
        redirect_to path, alert: "El envío está en curso o Gmail no lo confirmó. Comprueba el hilo antes de reenviar."
      end
    end

    def set_lead
      @lead = Lead.find(params[:id])
    end

    def load_owners
      @owners = User.where(role: :admin).order(:name)
    end

    def lead_params
      params.require(:lead).permit(:name, :email, :phone, :channel, :stage, :product, :tour_date,
        :participants, :follow_up_at, :lost_reason, :notes, :owner_id, :reservation_id, :lock_version, :wetravel_payment_url)
    end

    def persist_lead(template)
      note = params[:activity_note].to_s.strip.presence
      Lead.transaction do
        created = @lead.new_record?
        @lead.save!
        changes = @lead.saved_changes.slice(*Lead::TRACKED_FIELDS)
        if created || changes.present? || note
          @lead.activities.create!(actor: current_user, changeset: changes, note: note)
        end
      end
      redirect_to reservas_arc_lead_path(@lead), notice: "Lead guardado."
    rescue ActiveRecord::RecordInvalid
      render template, status: :unprocessable_entity
    end
  end
end
