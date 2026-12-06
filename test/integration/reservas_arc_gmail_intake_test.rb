require "test_helper"

class ReservasArcGmailIntakeTest < ActionDispatch::IntegrationTest
  test "gmail intake deduplicates messages, groups replies and distinguishes the web form" do
    ENV["RESERVAS_ARC_JARVIS_TOKEN"] = "gmail-intake-fixture"
    root = "/api/reservasarc/v1/gmail_leads"
    headers = { "Authorization" => "Bearer gmail-intake-fixture" }
    form = { message_id: "a01", thread_id: "a01", received_at: "2026-12-06T10:20:00-06:00",
      sender_email: "arenalrafting@gmail.com", subject: 'New message from "ARENAL RAFTING 4.0"',
      summary: "Consulta ficticia de tour", contact_email: "cliente@example.test", contact_name: "Cliente" }

    post root, params: form, as: :json
    assert_response :unauthorized
    post root, params: form, headers: headers, as: :json
    assert_response :success
    id = response.parsed_body.fetch("lead_id")
    assert_equal "website", response.parsed_body.fetch("channel")
    post root, params: form, headers: headers, as: :json
    assert_equal id, response.parsed_body.fetch("lead_id")
    assert_equal 1, ReservasArc::LeadMessage.count

    reply = form.merge(message_id: "a02", sender_email: "cliente@example.test", subject: "Re: consulta")
    post root, params: reply, headers: headers, as: :json
    assert_equal id, response.parsed_body.fetch("lead_id")
    assert_equal "website", response.parsed_body.fetch("channel")

    post root, params: reply.merge(message_id: "a03", thread_id: "a03"), headers: headers, as: :json
    assert_equal "email", response.parsed_body.fetch("channel")
    assert_equal 2, ReservasArc::Lead.count

    get "#{root}/a02", headers: headers
    assert_response :success
    assert_equal id, response.parsed_body.fetch("lead_id")
    post root, params: form.merge(thread_id: "b01"), headers: headers, as: :json
    assert_response :conflict
  ensure
    ENV.delete("RESERVAS_ARC_JARVIS_TOKEN")
  end
end
