require "test_helper"
require_relative "../../db/migrate/20261206000009_simplify_reservas_arc_lead_stages"

class ReservasArcCrmTest < ActionDispatch::IntegrationTest
  test "an admin can store and remove a WeTravel link without changing the lead stage" do
    admin = User.create!(name: "CRM Payment Admin", email: "crm-payment@example.test", password: "test-password-32", role: :admin)
    sign_in admin
    lead = ReservasArc::Lead.create!(name: "Consulta de pago", channel: "email", stage: "quoted")
    url = "https://www.wetravel.com/checkout/example?reference=test"

    get edit_reservas_arc_lead_path(lead)
    assert_select "a[href=?]", reservas_arc_lead_path(lead), text: "Volver al lead"

    patch reservas_arc_lead_path(lead), params: { lead: { wetravel_payment_url: url, lock_version: lead.lock_version } }
    assert_redirected_to reservas_arc_lead_path(lead)
    assert_equal "quoted", lead.reload.stage
    assert_equal url, lead.wetravel_payment_url
    get reservas_arc_lead_path(lead)
    assert_select "a[href=?]", url, text: "Abrir enlace de pago de WeTravel"

    patch reservas_arc_lead_path(lead), params: { lead: {
      wetravel_payment_url: "https://wetravel.com.example.test/checkout", lock_version: lead.lock_version
    } }
    assert_response :unprocessable_entity
    assert_equal url, lead.reload.wetravel_payment_url

    patch reservas_arc_lead_path(lead), params: { lead: { wetravel_payment_url: "", lock_version: lead.lock_version } }
    assert_redirected_to reservas_arc_lead_path(lead)
    assert_nil lead.reload.wetravel_payment_url
  end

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

    patch reservas_arc_lead_path(lead), params: { lead: { stage: "in_progress",
      follow_up_at: "2026-12-07T09:30", lock_version: lead.lock_version }, activity_note: "Enviar cotización" }
    assert_redirected_to reservas_arc_lead_path(lead)
    assert_equal "in_progress", lead.reload.stage
    assert_equal "2026-12-07 09:30", lead.follow_up_at.strftime("%Y-%m-%d %H:%M")
    assert_equal 2, lead.activities.count
    get reservas_arc_lead_path(lead)
    assert_select "article", text: /Enviar cotización/

    get reservas_arc_leads_path, params: { channel: "website", stage: "in_progress" }
    assert_response :success
    assert_select "tbody a", text: "Consulta Balsa"
    get reservas_arc_leads_path, params: { stage: "new" }
    assert_select "tbody a", text: "Consulta Balsa", count: 0
  end

  test "the migration preserves follow-up dates and historic stage entries" do
    admin = User.create!(name: "CRM Migration Admin", email: "crm-migration@example.test", password: "test-password-32", role: :admin)
    follow_up = Time.zone.parse("2026-12-07 09:30")
    lead = ReservasArc::Lead.create!(name: "Lead migrado", channel: "email", follow_up_at: follow_up)
    lead.update_columns(stage: "follow_up")
    historic = lead.activities.create!(actor: admin, changeset: { stage: ["new", "follow_up"] })
    replied = ReservasArc::Lead.create!(name: "Lead con respuesta", channel: "email")
    replied.replies.create!(status: "sent", sent_at: 1.hour.ago, gmail_message_id: "abc")
    reset = ReservasArc::Lead.create!(name: "Lead reabierto", channel: "email")
    reset.replies.create!(status: "sent", sent_at: 1.hour.ago, gmail_message_id: "def")
    reset.activities.create!(actor: admin, changeset: { stage: ["quoted", "new"] })

    migration = SimplifyReservasArcLeadStages.new
    migration.suppress_messages { migration.up }

    assert_equal "in_progress", lead.reload.stage
    assert_equal follow_up, lead.follow_up_at
    assert_equal ["new", "follow_up"], historic.reload.changeset.fetch("stage")
    assert_equal ["follow_up", "in_progress"], lead.activities.order(:id).last.changeset.fetch("stage")
    assert_equal "in_progress", replied.reload.stage
    assert_equal "new", reset.reload.stage
    sign_in admin
    get reservas_arc_lead_path(lead)
    assert_select "article", text: /Seguimiento → En atención y seguimiento/
  end

  test "conversion requires a confirmed reservation and operator cannot access CRM" do
    admin = User.create!(name: "CRM Admin", email: "crm-admin@example.test", password: "test-password-32", role: :admin)
    sign_in admin
    lead = ReservasArc::Lead.create!(name: "Consulta CRM", channel: "email")
    patch reservas_arc_lead_path(lead), params: { lead: { stage: "converted", lock_version: lead.lock_version } }
    assert_response :unprocessable_entity
    assert_equal "new", lead.reload.stage

    reservation = ReservasArc::Reservation.create!(channel: "PEEK", reference: "CRM-TEST", commercial_status: "confirmed")
    unconfirmed = ReservasArc::Reservation.create!(channel: "PEEK", reference: "CRM-UNCONFIRMED", commercial_status: "modified")
    patch reservas_arc_lead_path(lead), params: { lead: { stage: "converted", reservation_id: unconfirmed.id,
      lock_version: lead.lock_version } }
    assert_response :unprocessable_entity
    assert_equal "new", lead.reload.stage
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
