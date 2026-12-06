require "test_helper"
require_relative "../../db/migrate/20261206000003_seed_reservas_arc_tour_mappings"
require_relative "../../db/migrate/20261206000004_add_reservas_arc_combo_and_private_tour"

class ReservasArcAccessTest < ActionDispatch::IntegrationTest
  setup do
    @reservation = ReservasArc::Reservation.create!(channel: "PEEK", reference: "ARC-MENU-TEST")
    migration = SeedReservasArcTourMappings.new
    migration.suppress_messages { migration.up }
  end

  test "Jarvis receives the canonical product and the unchanged original label" do
    previous_token = ENV["RESERVAS_ARC_JARVIS_TOKEN"]
    ENV["RESERVAS_ARC_JARVIS_TOKEN"] = "tour-catalog-test"
    @reservation.update!(tour: "Sarapiquí IV Extreme")

    get "/api/reservasarc/v1/reservations/#{@reservation.id}",
      headers: { "Authorization" => "Bearer tour-catalog-test" }
    assert_response :success
    assert_equal "Sarapiquí IV Extreme", response.parsed_body.fetch("tour")
    assert_equal "Sarapiqui 3&4", response.parsed_body.fetch("canonical_product")
  ensure
    ENV["RESERVAS_ARC_JARVIS_TOKEN"] = previous_token
  end

  test "the combo and private tour are separate products and the test record is ignored" do
    migration = AddReservasArcComboAndPrivateTour.new
    migration.suppress_messages { migration.up }
    sign_in create_user(:admin)
    day = Date.current
    create_reservation("COMBO-TEST", day, "Rafting & Waterfall Rappeling")
    create_reservation("PRIVATE-TEST", day, "Private Tour (Class II, III & IV)")
    create_reservation("TEST-MCP-4691309982", day, nil)

    get reservas_arc_reservations_path
    assert_response :success
    assert_select "section[aria-label=?] tbody tr", "Rafting & Waterfall Rappeling", count: 1
    assert_select "section[aria-label=?] tbody tr", "Tour Privado", count: 1
    assert_select "tbody a", text: "TEST-MCP-4691309982", count: 0
  end

  test "administrators can find ReservasARC in the menu and open its records" do
    sign_in create_user(:admin)

    get guides_path
    assert_response :success
    assert_select "nav[aria-label='Navegación principal'] a[href=?]", reservas_arc_reservations_path,
      text: "ReservasARC", count: 1

    get reservas_arc_reservations_path
    assert_response :success
    get reservas_arc_reservation_path(@reservation)
    assert_response :success
  end

  test "operators do not see the menu entry and cannot open the routes directly" do
    sign_in create_user(:operador)

    get guides_path
    assert_response :success
    assert_select "nav a[href=?]", reservas_arc_reservations_path, count: 0

    get reservas_arc_reservations_path
    assert_redirected_to root_path
    get reservas_arc_reservation_path(@reservation)
    assert_redirected_to root_path
  end

  test "logged-out visitors must sign in to open ReservasARC" do
    get reservas_arc_reservations_path
    assert_redirected_to new_user_session_path
  end

  test "the list defaults to the Costa Rica tour date and groups reservations by product" do
    sign_in create_user(:admin)

    travel_to Time.utc(2026, 12, 6, 4) do
      today = Date.new(2026, 12, 5)
      create_reservation("BALSA-1", today, "Balsa River II & III")
      create_reservation("BALSA-2", today, " Balsa 2&3 ")
      create_reservation("SARA-1", today, "Sarapiquí IV")
      create_reservation("MISSING-PRODUCT", today, nil)
      create_reservation("TOMORROW", today.tomorrow, "Balsa River II & III")

      get reservas_arc_reservations_path
      assert_response :success
      assert_select "input[type='date'][value=?]", today.iso8601
      assert_select "section[aria-label='Balsa River II & III'] tbody tr", count: 2
      assert_select "section[aria-label='Sarapiqui 3&4'] tbody tr", count: 1
      assert_select "section[aria-label='Producto por revisar'] tbody tr", count: 1
      assert_select "tbody a", text: "TOMORROW", count: 0
      assert_select "a[href=?]", reservas_arc_reservations_path(tour_date: today.tomorrow.iso8601),
        text: "Ver mañana"
    end
  end

  test "filters by tour date and reference and allows reference searches across dates" do
    sign_in create_user(:admin)
    tour_date = Date.new(2026, 12, 20)
    create_reservation("SELECTED", tour_date, "Balsa River II & III")
    create_reservation("OTHER-ON-DATE", tour_date, "Balsa River II & III")
    create_reservation("OUTSIDE", tour_date.tomorrow, "Balsa River II & III")

    get reservas_arc_reservations_path, params: { tour_date: tour_date.iso8601, reference: "SELECTED" }
    assert_response :success
    assert_select "tbody a", text: "SELECTED", count: 1
    assert_select "tbody a", count: 1
    assert_select "a[href=?]", reservas_arc_reservations_path(reference: "SELECTED", scope: "all"),
      text: "Buscar esta referencia en todas las fechas"

    get reservas_arc_reservations_path, params: { scope: "all", reference: "OUTSIDE" }
    assert_response :success
    assert_select "tbody a", text: "OUTSIDE", count: 1
  end

  test "an invalid date falls back to today with a visible explanation" do
    sign_in create_user(:admin)

    get reservas_arc_reservations_path, params: { tour_date: "2026-02-31" }
    assert_response :success
    assert_select "[role='status']", text: /La fecha no es válida/
    assert_select "input[type='date'][value=?]", Date.current.iso8601
  end

  test "product totals include all filtered pages and exclude cancelled reservations" do
    sign_in create_user(:admin)
    day = Date.new(2026, 12, 20)
    51.times do |i|
      ReservasArc::Reservation.create!(channel: "PEEK", reference: "BALSA-TOTAL-#{i}",
        tour_date: day, tour: i.even? ? "Balsa River II & III" : " Balsa 2&3 ", participants: 2, commercial_status: "confirmed")
    end
    ReservasArc::Reservation.create!(channel: "PEEK", reference: "SARA-TOTAL", tour_date: day,
      tour: "Sarapiquí IV Extreme", participants: 3, commercial_status: "modified")
    ReservasArc::Reservation.create!(channel: "PEEK", reference: "UNKNOWN-PRODUCT", tour_date: day,
      participants: 1)
    ReservasArc::Reservation.create!(channel: "PEEK", reference: "NO-COUNT", tour_date: day, tour: "Balsa River II & III")
    ReservasArc::Reservation.create!(channel: "PEEK", reference: "CANCELLED-TOTAL", tour_date: day,
      tour: "Balsa River II & III", participants: 9, commercial_status: "cancelled")
    ReservasArc::Reservation.create!(channel: "PEEK", reference: "OTHER-DAY-TOTAL", tour_date: day.tomorrow,
      tour: "Balsa River II & III", participants: 10)

    [1, 2].each do |page|
      get reservas_arc_reservations_path, params: { tour_date: day.iso8601, page: page }
      assert_response :success
      assert_select "#reservasarc-people-total", text: "106"
      assert_select "aside dl div", count: 3
      assert_select "aside dt", text: "Balsa River II & III", count: 1
      assert_select "aside dd", text: "102", count: 1
      assert_select "aside dd", text: "3"
      assert_select "aside dd", text: "1"
    end

    get reservas_arc_reservations_path, params: { tour_date: day.iso8601, reference: "SARA-TOTAL" }
    assert_response :success
    assert_select "#reservasarc-people-total", text: "3"
    assert_select "aside dt", text: "Sarapiqui 3&4", count: 1
    assert_select "aside dt", text: "Balsa River II & III", count: 0
  end

  test "reservation details separate operations, contact, references and history" do
    sign_in create_user(:admin)
    day = Date.new(2026, 12, 6)
    @reservation.update!(tour: "Balsa River II & III", tour_date: day, tour_time: "09:15",
      participants: 4, pickup_place: "Hotel de prueba", pickup_time: "08:30",
      customer_name: "Cliente Prueba", email: "customer@example.test", commercial_origin: "WEBSITE",
      peek_voucher: "PEEK-151", agenda_reference: "ARC-151", commercial_status: "confirmed",
      verification_status: "verified", notes: "<img src='https://example.test/note'>")
    @reservation.events.create!(kind: "verification", event_key: "verify-detail",
      occurred_at: Time.utc(2026, 12, 6, 15), actor: "jarvis", payload: { agenda: "Coincide" })

    get reservas_arc_reservation_path(@reservation, tour_date: day.iso8601, reference: "PEEK-151")
    assert_response :success
    assert_select "h1", text: "Balsa River II & III"
    assert_select "[aria-label='Estado de la reserva'] li", text: "Estado: Confirmada"
    assert_select "[aria-label='Estado de la reserva'] li", text: "Verificación: Verificada"
    assert_select "section[aria-labelledby='reservation-operation-title']" do
      assert_select "dd", text: "09:15"
      assert_select "dd", text: "08:30"
      assert_select "dd", text: "Hotel de prueba"
      assert_select "img", count: 0
    end
    assert_select "section[aria-labelledby='reservation-contact-title'] dd", text: "customer@example.test"
    assert_select "details[open] dd", text: "Sitio web"
    assert_select "details[open] dd", text: "ARC-151"
    assert_select "section[aria-labelledby='reservation-history-title'] details summary", text: /Verificación/
    assert_select "section[aria-labelledby='reservation-history-title'] pre", text: /Coincide/
    assert_select "a[href=?]", reservas_arc_reservations_path(tour_date: day.iso8601, reference: "PEEK-151"),
      text: /Volver a reservas/
  end

  private

  def create_reservation(reference, date, product)
    ReservasArc::Reservation.create!(channel: "PEEK", reference: reference, tour_date: date, tour: product)
  end

  def create_user(role)
    User.create!(name: "ReservasARC #{role}", email: "reservasarc-#{role}@example.com",
      password: "test-password-32", role: role)
  end
end
