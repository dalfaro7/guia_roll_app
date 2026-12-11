module ReservasArc
  class AgencyContact < ApplicationRecord
    self.table_name = "reservas_arc_agency_contacts"

    belongs_to :agency, class_name: "ReservasArc::Agency"

    normalizes :name, with: ->(name) { name.squish }
    normalizes :email, with: ->(email) { email.strip.downcase.presence }
    normalizes :phone, with: ->(phone) { phone.strip.presence }

    validates :name, presence: true, length: { maximum: 255 }
    validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, length: { maximum: 255 },
      uniqueness: { scope: :agency_id }, allow_nil: true
    validates :phone, length: { maximum: 80 }
  end
end
