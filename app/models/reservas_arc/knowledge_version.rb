module ReservasArc
  class KnowledgeVersion < ApplicationRecord
    self.table_name = "reservas_arc_knowledge_versions"
    belongs_to :source, class_name: "ReservasArc::KnowledgeSource", inverse_of: :versions
    belongs_to :approved_by, class_name: "User", optional: true

    scope :approved, -> { where.not(approved_at: nil) }
    attr_readonly :source_id, :content, :content_digest
  end
end
