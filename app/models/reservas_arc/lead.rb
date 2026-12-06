module ReservasArc
  class Lead < ApplicationRecord
    self.table_name = "reservas_arc_leads"

    CHANNELS = {
      "email" => "Correo", "website" => "Formulario web", "whatsapp" => "WhatsApp", "other" => "Otro"
    }.freeze
    STAGES = {
      "new" => "Nuevo", "in_progress" => "En atención", "qualified" => "Calificado",
      "quoted" => "Cotizado", "follow_up" => "Seguimiento", "converted" => "Convertido",
      "lost" => "Perdido", "ineligible" => "No elegible"
    }.freeze
    TRACKED_FIELDS = %w[stage owner_id follow_up_at reservation_id lost_reason].freeze

    belongs_to :owner, class_name: "User", optional: true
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
    validate :confirmed_reservation_for_conversion
    validates :reservation, presence: true, if: -> { reservation_id.present? }
    validate :authorized_owner

    private

    def authorized_owner
      errors.add(:base, "El responsable debe ser un administrador.") if owner_id.present? && !owner&.admin?
    end

    def confirmed_reservation_for_conversion
      return unless stage == "converted" && (new_record? || will_save_change_to_stage? || will_save_change_to_reservation_id?)
      return if reservation && %w[confirmed modified].include?(reservation.commercial_status)

      errors.add(:base, "La conversión requiere una reserva confirmada en ReservasARC.")
    end
  end
end
