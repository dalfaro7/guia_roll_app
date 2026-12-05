module ReservasArc
  class ReservationEvent < ApplicationRecord
    self.table_name = "reservas_arc_reservation_events"

    belongs_to :reservation, class_name: "ReservasArc::Reservation"
  end
end
