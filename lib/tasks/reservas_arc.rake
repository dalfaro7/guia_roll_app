namespace :reservasarc do
  desc "Importar y verificar el historial desde una copia de PostgreSQL de ReservasARC"
  task import_legacy: :environment do
    result = ReservasArc::LegacyImport.call(source_url: ENV.fetch("RESERVAS_ARC_LEGACY_DATABASE_URL"))
    puts JSON.pretty_generate(result)
  end
end
