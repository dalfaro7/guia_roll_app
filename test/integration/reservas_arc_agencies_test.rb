require "test_helper"

class ReservasArcAgenciesTest < ActionDispatch::IntegrationTest
  setup do
    @admin = User.create!(name: "Admin Agency", email: "agency-admin@example.test", password: "test-password-32", role: :admin)
    @lead = ReservasArc::Lead.create!(name: "Contacto de agencia", channel: "email", stage: "quoted", gmail_thread_id: "original-thread")
  end

  test "an admin can create and link an agency without changing the lead conversation or stage" do
    sign_in @admin
    message = @lead.messages.create!(mailbox: "arc@example.test", message_id: "original-message",
      thread_id: @lead.gmail_thread_id, subject: "Consulta para grupos", received_at: Time.current)
    get new_reservas_arc_lead_agency_path(@lead)
    assert_response :success
    assert_select "input[name='agency[name]']"
    assert_select "input[name='contact[email]']"

    post reservas_arc_lead_agency_path(@lead), params: {
      agency: { name: "Viajes del Arenal" }, contact: { name: "Ana", email: "Ana@example.test" }
    }
    assert_redirected_to reservas_arc_lead_path(@lead)
    @lead.reload
    assert_equal "quoted", @lead.stage
    assert_equal "original-thread", @lead.gmail_thread_id
    assert_equal message, @lead.messages.sole
    assert_equal "ana@example.test", @lead.agency.contacts.sole.email
    follow_redirect!
    assert_select "a[href=?]", reservas_arc_agency_path(@lead.agency), text: "Viajes del Arenal"
    get reservas_arc_agency_path(@lead.agency)
    assert_select "a[href=?]", reservas_arc_lead_path(@lead)
    assert_select "a[href='mailto:ana@example.test']"

    post add_contact_reservas_arc_agency_path(@lead.agency), params: { contact: { name: "Luis", email: "luis@example.test" } }
    assert_redirected_to reservas_arc_agency_path(@lead.agency)
    assert_equal 2, @lead.agency.contacts.count
  end

  test "an admin can link an existing agency and invalid contacts roll back creation" do
    sign_in @admin
    agency = ReservasArc::Agency.create!(name: "Agencia existente")
    patch reservas_arc_lead_agency_path(@lead), params: { agency_id: agency.id, stage: "converted" }
    assert_redirected_to reservas_arc_lead_path(@lead)
    assert_equal agency, @lead.reload.agency
    assert_equal "quoted", @lead.stage

    assert_no_difference "ReservasArc::Agency.count" do
      post reservas_arc_lead_agency_path(@lead), params: { agency: { name: "Agencia nueva" }, contact: { email: "invalid" } }
    end
    assert_response :unprocessable_entity
    assert_equal agency, @lead.reload.agency
  end

  test "a visitor without admin access cannot create or link agencies" do
    assert_no_difference "ReservasArc::Agency.count" do
      post reservas_arc_lead_agency_path(@lead), params: { agency: { name: "Agencia nueva" } }
    end
    assert_response :redirect
    assert_nil @lead.reload.agency
  end
end
