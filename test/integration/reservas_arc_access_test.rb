require "test_helper"

class ReservasArcAccessTest < ActionDispatch::IntegrationTest
  setup do
    @reservation = ReservasArc::Reservation.create!(channel: "PEEK", reference: "ARC-MENU-TEST")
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
      create_reservation("BALSA-1", today, "Balsa")
      create_reservation("BALSA-2", today, " Balsa ")
      create_reservation("SARA-1", today, "Sarapiquí")
      create_reservation("MISSING-PRODUCT", today, nil)
      create_reservation("TOMORROW", today.tomorrow, "Balsa")

      get reservas_arc_reservations_path
      assert_response :success
      assert_select "input[type='date'][value=?]", today.iso8601
      assert_select "section[aria-label='Balsa'] tbody tr", count: 2
      assert_select "section[aria-label='Sarapiquí'] tbody tr", count: 1
      assert_select "section[aria-label='Sin producto'] tbody tr", count: 1
      assert_select "tbody a", text: "TOMORROW", count: 0
      assert_select "a[href=?]", reservas_arc_reservations_path(tour_date: today.tomorrow.iso8601),
        text: "Ver mañana"
    end
  end

  test "filters by tour date and reference and allows reference searches across dates" do
    sign_in create_user(:admin)
    tour_date = Date.new(2026, 12, 20)
    create_reservation("SELECTED", tour_date, "Balsa")
    create_reservation("OTHER-ON-DATE", tour_date, "Balsa")
    create_reservation("OUTSIDE", tour_date.tomorrow, "Balsa")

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
        tour_date: day, tour: i.even? ? "Balsa" : " Balsa ", participants: 2, commercial_status: "confirmed")
    end
    ReservasArc::Reservation.create!(channel: "PEEK", reference: "SARA-TOTAL", tour_date: day,
      tour: "Sarapiquí", participants: 3, commercial_status: "modified")
    ReservasArc::Reservation.create!(channel: "PEEK", reference: "UNKNOWN-PRODUCT", tour_date: day,
      participants: 1)
    ReservasArc::Reservation.create!(channel: "PEEK", reference: "NO-COUNT", tour_date: day, tour: "Balsa")
    ReservasArc::Reservation.create!(channel: "PEEK", reference: "CANCELLED-TOTAL", tour_date: day,
      tour: "Balsa", participants: 9, commercial_status: "cancelled")
    ReservasArc::Reservation.create!(channel: "PEEK", reference: "OTHER-DAY-TOTAL", tour_date: day.tomorrow,
      tour: "Balsa", participants: 10)

    [1, 2].each do |page|
      get reservas_arc_reservations_path, params: { tour_date: day.iso8601, page: page }
      assert_response :success
      assert_select "#reservasarc-people-total", text: "106"
      assert_select "aside dl div", count: 3
      assert_select "aside dt", text: "Balsa", count: 1
      assert_select "aside dd", text: "102", count: 1
      assert_select "aside dd", text: "3"
      assert_select "aside dd", text: "1"
    end

    get reservas_arc_reservations_path, params: { tour_date: day.iso8601, reference: "SARA-TOTAL" }
    assert_response :success
    assert_select "#reservasarc-people-total", text: "3"
    assert_select "aside dt", text: "Sarapiquí", count: 1
    assert_select "aside dt", text: "Balsa", count: 0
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
