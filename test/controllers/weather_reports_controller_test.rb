require "test_helper"

class WeatherReportsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(
      name: "Report Viewer",
      email: "report-viewer@example.com",
      password: "password123",
      role: :operador
    )
  end

  test "requires a signed in user" do
    get weather_reports_url

    assert_redirected_to new_user_session_url
  end

  test "shows only the newest report" do
    sign_in @user
    create_report("old", 3.hours.ago)
    create_report("second", 2.hours.ago)
    newest = create_report("newest", 1.hour.ago)

    get weather_reports_url

    assert_response :success
    assert_select "article.weather-report-card", count: 1
    assert_includes response.body, newest.title
    assert_not_includes response.body, "Informe second"
    assert_not_includes response.body, "Informe old"
  end

  test "publication requires an administrator" do
    sign_in @user
    assert_no_difference "WeatherReport.count" do
      post weather_reports_path, params: { weather_report: { body: "Informe" } }
    end
    assert_redirected_to root_path
  end

  test "administrator publishes and retries without a duplicate" do
    @user.update!(role: :admin)
    sign_in @user

    assert_difference "WeatherReport.count", 1 do
      post weather_reports_path, params: { weather_report: { body: "Datos no disponibles. Riesgo no determinado." } }
    end
    assert_redirected_to weather_reports_path
    report = WeatherReport.find_by!(source_uid: "jarvis-balsa:#{Time.current.in_time_zone("Central America").to_date.iso8601}")
    assert_equal WeatherReport::IMN_SOURCE_URLS.first, report.source_url
    assert_no_difference "WeatherReport.count" do
      post weather_reports_path, params: { weather_report: { body: "Informe actualizado. Riesgo no determinado." } }
    end
    assert_equal "Informe actualizado. Riesgo no determinado.", report.reload.body
  end

  test "administrator cannot publish more than 170 words" do
    @user.update!(role: :admin)
    sign_in @user
    assert_no_difference "WeatherReport.count" do
      post weather_reports_path, params: { weather_report: { body: ("dato " * 171).strip } }
    end
    assert_redirected_to weather_reports_path
  end

  private

  def create_report(uid, reported_at)
    WeatherReport.create!(
      source_uid: uid,
      title: "Informe #{uid}",
      body: "Contenido #{uid}",
      reported_at: reported_at,
      source_name: "ChatGPT",
      source_url: "https://chatgpt.com/share/example"
    )
  end
end
