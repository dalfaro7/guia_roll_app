module ReservasArc
  class LeadMessage < ApplicationRecord
    self.table_name = "reservas_arc_lead_messages"
    belongs_to :lead, class_name: "ReservasArc::Lead"

    def conversation_text
      original_body.presence || summary
    end
  end
end
