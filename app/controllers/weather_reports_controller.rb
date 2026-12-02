class WeatherReportsController < ApplicationController
  before_action :require_admin!, only: :create

  def index
    @weather_reports = WeatherReport.recent.limit(1)
  end

  # Publication through the authenticated Rails session. The signed import
  # endpoint remains unchanged. A retry updates the same local day's report.
  def create
    now = Time.current.in_time_zone("Central America")
    body = params.require(:weather_report).permit(:body).fetch(:body, "").to_s.strip
    if body.blank? || body.length > 10_000 || body.split.size > 170
      redirect_to weather_reports_path, alert: "El informe debe tener entre 1 y 170 palabras."
      return
    end

    uid = "jarvis-balsa:#{now.to_date.iso8601}"
    report = WeatherReport.find_or_initialize_by(source_uid: uid)
    report.assign_attributes(
      title: "Informe meteorológico operativo del río Balsa",
      body: body,
      reported_at: now,
      source_name: "ChatGPT (OpenAI) / IMN",
      source_url: WeatherReport::IMN_SOURCE_URLS.first
    )
    report.save!
    redirect_to weather_reports_path, notice: "Informe publicado correctamente."
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique
    redirect_to weather_reports_path, alert: "No se pudo publicar. Revise el informe y vuelva a consultar antes de reintentar."
  end
end
