module ReservasArc
  class GmailAuthorizationsController < ApplicationController
    before_action :require_admin!

    def create
      state = SecureRandom.urlsafe_base64(32)
      verifier = SecureRandom.urlsafe_base64(48)
      uri = LeadConversation.authorization_url(state: state, verifier: verifier)
      session[:reservas_arc_gmail_oauth] = { "state" => state, "verifier" => verifier,
        "actor_id" => current_user.id, "issued_at" => Time.current.to_i }
      redirect_to uri, allow_other_host: true
    rescue LeadConversation::Error
      redirect_to reservas_arc_leads_path, alert: "Configura el ID y el secreto del cliente OAuth de Gmail."
    end

    def callback
      response.set_header("Referrer-Policy", "no-referrer")
      response.set_header("Cache-Control", "no-store")
      pending = session.delete(:reservas_arc_gmail_oauth)
      unless pending && pending["actor_id"] == current_user.id && pending["issued_at"] >= 10.minutes.ago.to_i &&
          params[:state].is_a?(String) && ActiveSupport::SecurityUtils.secure_compare(pending["state"], params[:state]) &&
          params[:code].is_a?(String) && params[:code].present? && params[:error].blank?
        return redirect_to reservas_arc_leads_path, alert: "Autorización cancelada o vencida. Iníciala de nuevo desde el CRM."
      end

      LeadConversation.new.authorize_mailbox!(code: params[:code], verifier: pending.fetch("verifier"))
      redirect_to reservas_arc_leads_path, notice: "Gmail autorizado para ReservasARC."
    rescue LeadConversation::Error
      redirect_to reservas_arc_leads_path, alert: "Google no confirmó la conexión con el buzón de ARC. Revisa el cliente OAuth y los permisos."
    end
  end
end
