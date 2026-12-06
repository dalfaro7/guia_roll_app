module ReservasArc
  class LeadActivity < ApplicationRecord
    self.table_name = "reservas_arc_lead_activities"

    belongs_to :lead, class_name: "ReservasArc::Lead"
    belongs_to :actor, class_name: "User", optional: true
  end
end
