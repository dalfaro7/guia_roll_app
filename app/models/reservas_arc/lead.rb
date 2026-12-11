module ReservasArc
  class Lead < ApplicationRecord
    self.table_name = "reservas_arc_leads"

    CHANNELS = {
      "email" => "Correo", "website" => "Formulario web", "whatsapp" => "WhatsApp", "other" => "Otro"
    }.freeze
    STAGES = {
      "new" => "Nuevo", "in_progress" => "En atención y seguimiento", "waiting_reply" => "En espera de respuesta",
      "quoted" => "Cotizado", "pending_payment" => "Pendiente de pago", "converted" => "Convertido",
      "lost" => "Perdido", "ineligible" => "No aplica"
    }.freeze
    HISTORICAL_STAGES = STAGES.merge("qualified" => "Calificado", "follow_up" => "Seguimiento").freeze
    TRACKED_FIELDS = %w[stage owner_id follow_up_at reservation_id lost_reason].freeze

    belongs_to :owner, class_name: "User", optional: true
    belongs_to :agency, class_name: "ReservasArc::Agency", optional: true
    belongs_to :reservation, class_name: "ReservasArc::Reservation", optional: true
    has_many :activities, class_name: "ReservasArc::LeadActivity", dependent: :restrict_with_error

    has_many :messages, class_name: "ReservasArc::LeadMessage", dependent: :restrict_with_error
    has_many :replies, class_name: "ReservasArc::LeadReply", dependent: :restrict_with_error

    validates :name, presence: true
    validates :channel, inclusion: { in: CHANNELS.keys }
    validates :stage, inclusion: { in: STAGES.keys }
    validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true
    validates :participants, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
    validates :lost_reason, presence: true, if: -> { stage == "lost" }
    normalizes :wetravel_payment_url, with: ->(url) { url.strip.presence }
    validate :official_wetravel_url, if: -> { wetravel_payment_url.present? }
    validate :confirmed_reservation_for_conversion
    validates :reservation, presence: true, if: -> { reservation_id.present? }
    validate :authorized_owner

    # Called with the lead locked in the transaction that records the first reply.
    def record_first_response!
      return unless stage == "new"

      update!(stage: "in_progress")
      activities.create!(changeset: { "stage" => saved_change_to_stage }, note: "Primera respuesta confirmada en Gmail.")
    end

    private

    def official_wetravel_url
      url = URI.parse(wetravel_payment_url)
      host = url.host.to_s.downcase
      return if url.is_a?(URI::HTTPS) && url.port == 443 && url.userinfo.nil? &&
        (host == "wetravel.com" || host.end_with?(".wetravel.com")) &&
        url.path.present? && url.path != "/" && wetravel_payment_url.length <= 2_048

      errors.add(:base, "Ingresa un enlace HTTPS de pago de WeTravel.")
    rescue URI::InvalidURIError
      errors.add(:base, "Ingresa un enlace HTTPS de pago de WeTravel.")
    end

    def authorized_owner
      errors.add(:base, "El responsable debe ser un administrador.") if owner_id.present? && !owner&.admin?
    end

    def confirmed_reservation_for_conversion
      return unless stage == "converted" && (new_record? || will_save_change_to_stage? || will_save_change_to_reservation_id?)
      return if reservation&.commercial_status == "confirmed"

      errors.add(:base, "La conversión requiere una reserva confirmada en ReservasARC.")
    end
  end
end
