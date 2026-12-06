module ReservasArc
  class LeadReply < ApplicationRecord
    self.table_name = "reservas_arc_lead_replies"
    belongs_to :lead
    belongs_to :actor, class_name: "User", optional: true

    validates :body, length: { maximum: 10_000 }, allow_nil: true
  end
end
