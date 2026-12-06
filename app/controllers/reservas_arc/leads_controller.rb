module ReservasArc
  class LeadsController < ApplicationController
    before_action :require_admin!
    before_action :set_lead, only: [:show, :edit, :update]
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

    def set_lead
      @lead = Lead.find(params[:id])
    end

    def load_owners
      @owners = User.where(role: :admin).order(:name)
    end

    def lead_params
      params.require(:lead).permit(:name, :email, :phone, :channel, :stage, :product, :tour_date,
        :participants, :follow_up_at, :lost_reason, :notes, :owner_id, :reservation_id, :lock_version)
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
