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

  private

  def create_user(role)
    User.create!(name: "ReservasARC #{role}", email: "reservasarc-#{role}@example.com",
      password: "test-password-32", role: role)
  end
end
