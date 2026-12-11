module ReservasArc
  class AgenciesController < ApplicationController
    before_action :require_admin!

    def index
      @agencies = Agency.order(:name)
    end

    def show
      @agency = Agency.find(params[:id])
      @contacts = @agency.contacts.order(:name)
      @leads = @agency.leads.order(id: :desc)
      @contact = @agency.contacts.build
    end

    def add_contact
      agency = Agency.find(params[:id])
      contact = agency.contacts.build(params.expect(contact: [:name, :email, :phone]))
      if contact.save
        redirect_to reservas_arc_agency_path(agency), notice: "Contacto guardado.", status: :see_other
      else
        @agency = agency
        @contacts = agency.contacts.order(:name)
        @leads = agency.leads.order(id: :desc)
        @contact = contact
        render :show, status: :unprocessable_entity
      end
    rescue ActiveRecord::RecordNotUnique
      redirect_to reservas_arc_agency_path(agency), alert: "Ese correo ya pertenece a un contacto de la agencia.", status: :see_other
    end
  end
end
