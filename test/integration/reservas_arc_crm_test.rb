require "test_helper"

class ReservasArcCrmTest < ActionDispatch::IntegrationTest
  test "admin can capture, filter and follow up a lead with a timeline" do
    admin = User.create!(name: "CRM Admin", email: "crm-admin@example.test", password: "test-password-32", role: :admin)
    sign_in admin
    get new_reservas_arc_lead_path
    assert_response :success
    assert_select "form[action=?] input[name=?]", reservas_arc_leads_path, "lead[name]"
    post reservas_arc_leads_path, params: { lead: { name: "Consulta Balsa", channel: "website", owner_id: admin.id },
      activity_note: "Consulta ficticia recibida" }
    lead = ReservasArc::Lead.find_by!(name: "Consulta Balsa")
    assert_redirected_to reservas_arc_lead_path(lead)

    patch reservas_arc_lead_path(lead), params: { lead: { stage: "follow_up",
      follow_up_at: "2026-12-07T09:30", lock_version: lead.lock_version }, activity_note: "Enviar cotización" }
    assert_redirected_to reservas_arc_lead_path(lead)
    assert_equal "follow_up", lead.reload.stage
    assert_equal 2, lead.activities.count
    get reservas_arc_lead_path(lead)
    assert_select "article", text: /Enviar cotización/

    get reservas_arc_leads_path, params: { channel: "website", stage: "follow_up" }
    assert_response :success
    assert_select "tbody a", text: "Consulta Balsa"
    get reservas_arc_leads_path, params: { stage: "new" }
    assert_select "tbody a", text: "Consulta Balsa", count: 0
  end

  test "conversion requires a confirmed reservation and operator cannot access CRM" do
    admin = User.create!(name: "CRM Admin", email: "crm-admin@example.test", password: "test-password-32", role: :admin)
    sign_in admin
    lead = ReservasArc::Lead.create!(name: "Consulta CRM", channel: "email")
    patch reservas_arc_lead_path(lead), params: { lead: { stage: "converted", lock_version: lead.lock_version } }
    assert_response :unprocessable_entity
    assert_equal "new", lead.reload.stage

    reservation = ReservasArc::Reservation.create!(channel: "PEEK", reference: "CRM-TEST", commercial_status: "confirmed")
    patch reservas_arc_lead_path(lead), params: { lead: { stage: "converted", reservation_id: reservation.id,
      lock_version: lead.lock_version } }
    assert_redirected_to reservas_arc_lead_path(lead)
    assert_equal reservation, lead.reload.reservation

    sign_out admin
    operator = User.create!(name: "CRM Operator", email: "crm-op@example.test", password: "test-password-32", role: :operador)
    sign_in operator
    get reservas_arc_lead_path(lead)
    assert_redirected_to root_path
    post reservas_arc_leads_path, params: { lead: { name: "No autorizado", channel: "email" } }
    assert_redirected_to root_path
    refute ReservasArc::Lead.exists?(name: "No autorizado")
  end
end
