module ReservasArc
  class Reservation < ApplicationRecord
    self.table_name = "reservas_arc_reservations"

    scope :operational, -> { where.not(reference: "TEST-MCP-4691309982") }

    has_many :events, class_name: "ReservasArc::ReservationEvent", dependent: :restrict_with_exception

    validates :channel, inclusion: { in: %w[PEEK VIATOR GYG] }
    validates :reference, presence: true
    validates :commercial_origin, inclusion: { in: %w[WEBSITE DIRECT VIATOR GYG ARC_AGENCY UNKNOWN] }, allow_nil: true
    validates :commercial_status, inclusion: { in: %w[unknown confirmed modified cancelled] }
    validates :verification_status, inclusion: { in: %w[pending partial verified discrepancy not_found access_error] }
    validates :participants, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
    validates :amount, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true

    def self.matching(reference)
      where("? IN (reference, origin_reference, peek_voucher, agenda_reference)", reference)
    end
  end
end
