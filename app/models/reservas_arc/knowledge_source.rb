module ReservasArc
  class KnowledgeSource < ApplicationRecord
    self.table_name = "reservas_arc_knowledge_sources"
    CATEGORIES = { "tour" => "Tours", "faq" => "Preguntas frecuentes", "safety" => "Seguridad",
      "cancellation" => "Cancelaciones", "blog" => "Blog" }.freeze

    has_many :versions, class_name: "ReservasArc::KnowledgeVersion", foreign_key: :source_id,
      dependent: :restrict_with_error, inverse_of: :source

    validates :title, presence: true, length: { maximum: 200 }
    validates :category, inclusion: { in: CATEGORIES.keys }
    validates :url, presence: true, uniqueness: true, length: { maximum: 255 }
    validates :product, length: { maximum: 200 }
    validate :official_url

    def latest_version
      versions.order(id: :desc).first
    end

    def import!(content)
      digest = Digest::SHA256.hexdigest(content)
      with_lock do
        latest = latest_version
        latest&.content_digest == digest ? latest : versions.create!(content: content, content_digest: digest)
      end
    end

    private

    def official_url
      KnowledgeWebPage.uri!(url)
    rescue KnowledgeWebPage::Error
      errors.add(:url, "debe ser una página HTTPS de arenalrafting.com")
    end
  end
end
