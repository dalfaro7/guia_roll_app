class CreateReservasArcKnowledgeBase < ActiveRecord::Migration[8.1]
  SOURCES = {
    "tour" => {
      "Balsa River II & III" => "/arenal-rafting-tours-la-fortuna/balsa-river-white-water-rafting-class-ii-iii/",
      "Balsa River III & IV" => "/arenal-rafting-tours-la-fortuna/balsa-river-white-water-rafting-class-3-4-la-fortuna/",
      "Sarapiqui 3&4" => "/arenal-rafting-tours-la-fortuna/rio-sarapiqui-river/",
      "Sarapiqui PM" => "/arenal-rafting-tours-la-fortuna/rio-sarapiqui-class-iii-afternoon-tour/",
      "Rafting & Waterfall Rappeling" => "/combo-rafting-canyoning/",
      "Tour Privado" => "/arenal-rafting-tours-la-fortuna/private-rafting-tour-in-costa-rica-with-arenal-rafting/"
    },
    "faq" => { "Preguntas frecuentes" => "/frequent-ask-questions/" },
    "safety" => { "Seguridad operativa" => "/arenal-rafting-risk-assessment/" },
    "cancellation" => { "Política de cancelación y reembolso" => "/cancellation-refund-policy/" },
    "blog" => {
      "Blog · The River Society" => "/arenal-rafting-blog-the-river-society/",
      "Blog · Formación y estándares de seguridad" => "/professional-training-licensing-international-safety-standards/",
      "Blog · Guía de niveles de rápidos" => "/%F0%9F%9B%B6-guide-to-choosing-the-right-level-of-rapids/"
    }
  }.freeze

  def up
    create_table :reservas_arc_knowledge_sources do |t|
      t.string :title, null: false
      t.string :category, null: false
      t.string :url, null: false
      t.string :product
      t.timestamps
    end
    add_index :reservas_arc_knowledge_sources, :url, unique: true

    create_table :reservas_arc_knowledge_versions do |t|
      t.references :source, null: false, foreign_key: { to_table: :reservas_arc_knowledge_sources }
      t.text :content, null: false
      t.string :content_digest, null: false
      t.datetime :approved_at
      t.references :approved_by, foreign_key: { to_table: :users }
      t.timestamps
    end
    add_column :reservas_arc_lead_replies, :knowledge_version_ids, :jsonb, default: [], null: false

    SOURCES.each do |category, entries|
      entries.each do |title, path|
        product = title if category == "tour"
        execute <<~SQL
          INSERT INTO reservas_arc_knowledge_sources (title, category, url, product, created_at, updated_at)
          VALUES (#{connection.quote(title)}, #{connection.quote(category)},
            #{connection.quote("https://arenalrafting.com#{path}")}, #{connection.quote(product)}, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
        SQL
      end
    end
  end

  def down
    remove_column :reservas_arc_lead_replies, :knowledge_version_ids
    drop_table :reservas_arc_knowledge_versions
    drop_table :reservas_arc_knowledge_sources
  end
end
