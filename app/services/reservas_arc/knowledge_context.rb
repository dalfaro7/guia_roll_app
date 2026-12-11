module ReservasArc
  class KnowledgeContext
    TOPICS = {
      "safety" => /\b(?:safety|seguridad|rescate|rescue|kayak\w*|evacu\w*)\b/,
      "cancellation" => /\b(?:cancel\w*|refund\w*|reembols\w*|reprogram\w*|reschedul\w*)\b/
    }.freeze
    COMMON = %w[para with that from have this during rafting tour tours arenal company cliente pregunta
      consulta acerca sobre contacto does what when which want would whether river ride trip].freeze

    def self.for(lead:, messages:)
      question = messages.map(&:conversation_text).join(" ")
      normalized = normalize(question)
      terms = keywords(normalized)
      terms |= %w[seguridad safety rescate rescue kayak kayaker kayakers] if TOPICS.fetch("safety").match?(normalized)
      terms |= %w[cancelacion cancellation refund reembolso reschedule] if TOPICS.fetch("cancellation").match?(normalized)
      product = normalize(lead.product)
      active = KnowledgeVersion.approved.group(:source_id).select("MAX(id)")

      KnowledgeVersion.where(id: active).includes(:source).filter_map do |version|
        source = version.source
        source_product = normalize(source.product)
        next if product.present? && source_product.present? && product != source_product

        text = relevant_excerpt(version.content, terms)
        overlap = score(normalize("#{source.title} #{text}"), terms)
        next if overlap.zero? && !(product.present? && product == source_product)

        points = overlap + (product.present? && product == source_product ? 8 : 0)
        points += 12 if TOPICS[source.category]&.match?(normalized)
        points -= 2 if source.category == "blog"
        next if points <= 0

        { version: version, text: text, points: points }
      end.sort_by { |item| [-item.fetch(:points), item.fetch(:version).id] }.first(3)
    end

    def self.relevant_excerpt(content, terms)
      lines = content.lines
      strongest = lines.each_index.sort_by { |index| [-score(normalize(lines[index]), terms), index] }.first(10)
      selected = strongest.flat_map { |index| [index - 1, index, index + 1] }
                         .select { |index| index >= 0 && index < lines.length }.uniq.sort
      selected.map { |index| lines[index] }.join.first(3_500)
    end

    def self.normalize(text)
      I18n.transliterate(text.to_s).downcase.strip
    end

    def self.keywords(text)
      text.scan(/[a-z0-9]{4,}/).uniq.reject { |word| COMMON.include?(word) }.first(50)
    end

    def self.score(text, terms)
      words = keywords(text).to_set
      terms.count { |term| words.include?(term) }
    end
    private_class_method :relevant_excerpt, :normalize, :keywords, :score
  end
end
