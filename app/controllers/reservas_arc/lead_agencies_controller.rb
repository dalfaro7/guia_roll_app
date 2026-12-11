module ReservasArc
  class LeadAgenciesController < ApplicationController
    before_action :require_admin!
    before_action :set_lead

    def new
      @agency = Agency.new
      @contact = AgencyContact.new(name: @lead.name, email: @lead.email, phone: @lead.phone)
      load_agencies
    end

    def update
      agency = Agency.find(params[:agency_id])
      @lead.with_lock { @lead.update!(agency: agency) }
      redirect_to reservas_arc_lead_path(@lead), notice: "Agencia vinculada.", status: :see_other
    rescue ActiveRecord::RecordNotFound
      redirect_to new_reservas_arc_lead_agency_path(@lead), alert: "Selecciona una agencia existente.", status: :see_other
    rescue ActiveRecord::RecordInvalid => error
      redirect_to new_reservas_arc_lead_agency_path(@lead), alert: error.record.errors.full_messages.to_sentence, status: :see_other
    end

    def create
      @agency = Agency.new(params.expect(agency: [:name]))
      contact_attributes = params.fetch(:contact, ActionController::Parameters.new).permit(:name, :email, :phone)
      @contact = AgencyContact.new(contact_attributes.merge(agency: @agency))

      @lead.with_lock do
        @agency.save!
        @contact.save! if contact_attributes.values.any?(&:present?)
        @lead.update!(agency: @agency)
      end
      redirect_to reservas_arc_lead_path(@lead), notice: "Agencia creada y vinculada.", status: :see_other
    rescue ActiveRecord::RecordInvalid => error
      @link_errors = error.record.errors.full_messages
      load_agencies
      render :new, status: :unprocessable_entity
    rescue ActiveRecord::RecordNotUnique
      @link_errors = ["Ya existe una agencia con ese nombre. Selecciónala en la lista."]
      load_agencies
      render :new, status: :unprocessable_entity
    end

    private

    def set_lead
      @lead = Lead.find(params[:lead_id])
    end

    def load_agencies
      @agencies = Agency.order(:name)
    end
  end
end
