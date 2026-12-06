module ReservasArc
  class LeadReply < ApplicationRecord
    self.table_name = "reservas_arc_lead_replies"
    belongs_to :lead
    belongs_to :actor, class_name: "User", optional: true

    validates :body, length: { maximum: 10_000 }, allow_nil: true, unless: :imported_from_gmail?

    QUOTED_LINE = /\A\s*>/
    QUOTE_DATE = /\A(?:On|El|Le|Am|Em)\s+(?:[\p{L}.]+,?\s+){0,2}\d/i
    QUOTE_ATTRIBUTION = /\A(?:On\b.+\bwrote:|El\b.+\bescribi[oó]:|Le\b.+\ba [ée]crit\s*:|Am\b.+\bschrieb\b.*:|Em\b.+\bescreveu:)\z/i
    ORIGINAL_MESSAGE = /\A-{2,}\s*(?:Original Message|Mensaje original|Message d'origine|Urspr.ngliche Nachricht|Mensagem original)\s*-{2,}\z/i

    def imported_from_gmail?
      status == "sent" && actor_id.nil? && gmail_message_id.present?
    end

    def conversation_body
      return body unless imported_from_gmail? && body.present?

      lines = body.lines(chomp: true)
      boundary = lines.each_index.find do |index|
        ORIGINAL_MESSAGE.match?(lines[index].strip) || quoted_context_starts?(lines, index)
      end
      lines = lines.take(boundary) if boundary

      lines.reject { |line| QUOTED_LINE.match?(line) }.join("\n").strip.presence
    end

    private

    def quoted_context_starts?(lines, index)
      # Gmail can wrap the localized attribution across several lines.
      return false unless QUOTE_DATE.match?(lines[index].strip)

      (1..4).any? do |length|
        attribution = lines[index, length].to_a.join(" ").squish
        next false unless QUOTE_ATTRIBUTION.match?(attribution)

        next_line = lines.drop(index + length).find(&:present?)
        next_line && QUOTED_LINE.match?(next_line)
      end
    end
  end
end
