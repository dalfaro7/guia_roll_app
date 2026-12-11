module ReservasArc
  class Agency < ApplicationRecord
    self.table_name = "reservas_arc_agencies"

    has_many :contacts, class_name: "ReservasArc::AgencyContact", dependent: :restrict_with_error
    has_many :leads, class_name: "ReservasArc::Lead", dependent: :restrict_with_error

    normalizes :name, with: ->(name) { name.squish }
    validates :name, presence: true, length: { maximum: 255 }, uniqueness: { case_sensitive: false }
  end
end
