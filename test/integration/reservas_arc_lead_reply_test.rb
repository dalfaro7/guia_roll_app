require "test_helper"

class ReservasArcLeadReplyTest < ActionDispatch::IntegrationTest
  setup do
    @admin = User.create!(name: "CRM Admin", email: "admin-reply@example.test", password: "test-password-32", role: :admin)
    @lead = ReservasArc::Lead.create!(name: "Consulta interna", channel: "email", email: "reservas-interno@example.test",
      gmail_mailbox: "arenalrafting@gmail.com", gmail_thread_id: "abc")
    @lead.messages.create!(mailbox: @lead.gmail_mailbox, thread_id: "abc", message_id: "abc",
      subject: "Prueba interna", summary: "Consulta de prueba", received_at: Time.current)
  end

  test "two requests for a reply make one Gmail send and one conversation entry" do
    sign_in @admin
    post prepare_reply_reservas_arc_lead_path(@lead)
    draft = @lead.replies.find_by!(status: "draft")
    assert_equal "new", @lead.reload.stage
    sends = []
    with_gmail(sends) do
      2.times do
        post send_reply_reservas_arc_lead_path(@lead), params: { reply_id: draft.id, gmail_reply_body: "Respuesta de prueba" }
        assert_redirected_to reservas_arc_lead_path(@lead, anchor: "conversation")
      end
    end

    assert_equal 1, sends.length
    assert_equal "abc", sends.first.fetch(:threadId)
    email = Mail.read_from_string(Base64.urlsafe_decode64(sends.first.fetch(:raw)))
    assert_equal [@lead.email], email.to
    assert_equal "Prueba interna", email.subject
    assert_equal "parent@example.test", email.in_reply_to
    assert_equal "parent@example.test", email.references
    assert_equal ["sent", "def", @admin.id], draft.reload.attributes.values_at("status", "gmail_message_id", "actor_id")
    assert_equal 1, @lead.replies.count
    assert_equal "in_progress", @lead.reload.stage
    assert_equal [["new", "in_progress"]], @lead.activities.map { |activity| activity.changeset.fetch("stage") }
    get reservas_arc_lead_path(@lead)
    assert_select "#conversation article", count: 2
  end

  test "operator cannot send and an unconfirmed call remains blocked" do
    draft = @lead.replies.create!
    operator = User.create!(name: "Operador", email: "operator-reply@example.test", password: "test-password-32", role: :operador)
    sign_in operator
    post send_reply_reservas_arc_lead_path(@lead), params: { reply_id: draft.id, gmail_reply_body: "Respuesta de prueba" }
    assert_redirected_to root_path
    assert_equal "draft", draft.reload.status

    sign_in @admin
    sends = []
    with_gmail(sends, timeout: true) do
      post send_reply_reservas_arc_lead_path(@lead), params: { reply_id: draft.id, gmail_reply_body: "Respuesta de prueba" }
      assert_equal "uncertain", draft.reload.status
      post send_reply_reservas_arc_lead_path(@lead), params: { reply_id: draft.id, gmail_reply_body: "Otro intento" }
    end
    assert_equal 1, sends.length
    assert_equal "Respuesta de prueba", draft.reload.body
    assert_equal "new", @lead.reload.stage
  end

  test "sync imports a direct Gmail response once without counting the original or another recipient" do
    sign_in @admin
    @lead.update!(stage: "quoted")
    @lead.replies.create!(status: "sent", gmail_message_id: "def", sent_at: Time.current, actor: @admin)
    sends = []
    with_gmail(sends, metadata_only: true) do
      post sync_gmail_reservas_arc_lead_path(@lead)
      assert_redirected_to reservas_arc_lead_path(@lead, anchor: "conversation")
    end
    assert_nil @lead.replies.find_by!(gmail_message_id: "bcd").body

    with_gmail(sends) do
      2.times do
        post sync_gmail_reservas_arc_lead_path(@lead)
        assert_redirected_to reservas_arc_lead_path(@lead, anchor: "conversation")
      end
    end
    external = @lead.replies.find_by!(gmail_message_id: "bcd")
    assert_equal "Re: Prueba interna", external.gmail_subject
    assert_equal @lead.email, external.recipient
    assert_nil external.actor_id
    assert_equal "Texto original desde Gmail.\nSegunda línea.", external.body
    assert_equal 2, @lead.replies.count
    assert_equal "quoted", @lead.reload.stage
    assert_empty sends
    get reservas_arc_lead_path(@lead)
    assert_select "#conversation article", text: /Enviado desde Gmail/
    assert_select "#conversation article", text: /Texto original desde Gmail/
  end

  test "the first reply synced from Gmail moves a new lead into attention and follow-up" do
    sign_in @admin
    follow_up = 3.days.from_now.change(usec: 0)
    @lead.update!(follow_up_at: follow_up)
    with_gmail([]) do
      post sync_gmail_reservas_arc_lead_path(@lead)
      assert_redirected_to reservas_arc_lead_path(@lead, anchor: "conversation")
    end
    assert_equal "in_progress", @lead.reload.stage
    assert_equal follow_up, @lead.follow_up_at
    assert_equal ["new", "in_progress"], @lead.activities.sole.changeset.fetch("stage")
  end

  test "background sync returns the updated conversation without sending or duplicating a reply" do
    sign_in @admin
    sends = []

    with_gmail(sends) do
      get reservas_arc_lead_path(@lead)
      assert_select "[data-controller='lead-conversation'] form[data-lead-conversation-target='form']"

      post sync_gmail_reservas_arc_lead_path(@lead), as: :json
      assert_response :success
      assert_includes response.parsed_body.fetch("messages_html"), "Texto original desde Gmail."
      assert_equal "En atención y seguimiento", response.parsed_body.fetch("stage")

      assert_no_difference -> { @lead.replies.count } do
        post sync_gmail_reservas_arc_lead_path(@lead), as: :json
      end
      assert_response :success
      assert_nil response.parsed_body["messages_html"]
    end

    assert_empty sends
  end

  test "background sync imports customer replies in their original language and enriches Jarvis messages" do
    sign_in @admin
    @lead.update!(stage: "quoted")
    existing = @lead.messages.create!(mailbox: @lead.gmail_mailbox, thread_id: "abc", message_id: "ace",
      subject: "Mensaje existente", summary: "Resumen de Jarvis", received_at: Time.current)
    sends = []

    with_gmail(sends, customer_replies: true) do
      assert_difference -> { @lead.messages.count }, 1 do
        post sync_gmail_reservas_arc_lead_path(@lead), as: :json
      end
      assert_response :success
      html = response.parsed_body.fetch("messages_html")
      assert_includes html, "Olá, ainda há vagas para amanhã?"
      assert_includes html, "ありがとうございます。"
      refute_includes html, "Resumen de Jarvis"
      refute_includes html, "Mensaje ajeno"
      assert_equal "Resumen de Jarvis", existing.reload.summary
      assert_equal "ありがとうございます。", existing.original_body

      assert_no_difference [-> { @lead.messages.count }, -> { @lead.replies.count }] do
        post sync_gmail_reservas_arc_lead_path(@lead), as: :json
      end
      assert_equal "La conversación ya está al día.", response.parsed_body.fetch("status")
      assert_equal "quoted", @lead.reload.stage
    end

    assert_empty sends
  end

  test "the conversation hides quoted form details from Gmail while retaining the stored message" do
    sign_in @admin
    original = "Hello,\n\nThank you for reaching out.\nBest regards,\n\n" \
      "El sáb, 5 dic 2026 a la(s) 2:02 p.m., ARENAL RAFTING (\narenalrafting@gmail.com) escribió:\n\n" \
      "> Full Name: Test Guest\n> Original form details\n\n-- \nFirma automática"
    reply = @lead.replies.create!(status: "sent", gmail_message_id: "bcd", sent_at: Time.current, body: original)
    get reservas_arc_lead_path(@lead)
    assert_response :success
    assert_select "#conversation article", text: /Thank you for reaching out/
    assert_select "#conversation article", text: /Best regards/
    assert_select "#conversation article", text: /Original form details|Firma automática|escribió:/, count: 0
    assert_equal original, reply.reload.body
  end

  test "AI writes an editable draft without sending a message" do
    sign_in @admin
    source = ReservasArc::KnowledgeSource.create!(title: "Consulta de prueba", category: "faq",
      url: "https://arenalrafting.com/test-draft-source/")
    approved = source.import!("Approved inquiry details for testing.")
    approved.update!(approved_by: @admin, approved_at: Time.current)
    source.import!("Unapproved content is never included.")
    gateway_class = ReservasArc::LeadConversation
    original = gateway_class.instance_method(:request)
    model = ENV["RESERVAS_ARC_OPENAI_MODEL"]
    api_key = ENV["RESERVAS_ARC_OPENAI_API_KEY"]
    ENV["RESERVAS_ARC_OPENAI_MODEL"] = "local-test"
    ENV["RESERVAS_ARC_OPENAI_API_KEY"] = "local-test"
    requests = []
    gateway_class.define_method(:request) do |url, json: nil, **|
      requests << [url, json]
      { "output" => [{ "content" => [{ "type" => "output_text", "text" => "Thank you for your inquiry." }] }] }
    end

    post prepare_reply_reservas_arc_lead_path(@lead), params: { suggest: "1" }
    assert_empty requests
    assert_empty @lead.replies
    post prepare_reply_reservas_arc_lead_path(@lead), params: { suggest: "1", original_language: "Inglés" }
    assert_redirected_to reservas_arc_lead_path(@lead, anchor: "conversation")
    assert_equal "Thank you for your inquiry.", @lead.replies.find_by!(status: "draft").body
    assert_equal ["https://api.openai.com/v1/responses"], requests.map(&:first)
    assert_equal false, requests.first.last[:store]
    get reservas_arc_lead_path(@lead)
    assert_includes requests.first.last.fetch(:instructions), "Inglés"
    assert_includes requests.first.last.fetch(:input), "Approved inquiry details"
    refute_includes requests.first.last.fetch(:input), "Unapproved content"
    assert_equal [approved.id], @lead.replies.find_by!(status: "draft").knowledge_version_ids
    assert_select "textarea[name='gmail_reply_body']", text: "Thank you for your inquiry."
    assert_select "summary", text: "Fuentes del borrador"
  ensure
    gateway_class.define_method(:request, original)
    gateway_class.send(:private, :request)
    ENV["RESERVAS_ARC_OPENAI_MODEL"] = model
    ENV["RESERVAS_ARC_OPENAI_API_KEY"] = api_key
  end

  test "OAuth uses PKCE and stores the token only after verified consent for the work mailbox" do
    sign_in @admin
    with_gmail([]) do
      post reservas_arc_authorize_gmail_path
      assert_response :redirect
      uri = URI(response.location)
      query = URI.decode_www_form(uri.query).to_h
      assert_equal "accounts.google.com", uri.host
      assert_equal "S256", query["code_challenge_method"]
      assert_equal ReservasArc::LeadConversation::REDIRECT_URI, query["redirect_uri"]
      get reservas_arc_gmail_callback_path, params: { state: query["state"], code: "local-test-code" }
      assert_redirected_to reservas_arc_leads_path
      record = ReservasArc::GmailAuthorization.find_by!(client_id: "local-test")
      assert_equal "local-refresh", ReservasArc::LeadConversation.refresh_token
      refute_includes record.encrypted_refresh_token, "local-refresh"
      get reservas_arc_gmail_callback_path, params: { state: query["state"], code: "local-test-code" }
      assert_match(/vencida/, flash[:alert])
    end
  end

  private

  def with_gmail(sends, timeout: false, metadata_only: false, customer_replies: false)
    gateway_class = ReservasArc::LeadConversation
    original = gateway_class.instance_method(:request)
    keys = gateway_class::OAUTH_KEYS
    prior = ENV.to_h.slice(*keys)
    keys.each { |key| ENV[key] = "local-test" }
    gateway_class.define_method(:request) do |url, json: nil, form: nil, **|
      case url
      when "https://oauth2.googleapis.com/token"
        result = { "access_token" => "local-test" }
        if form[:grant_type] == "authorization_code"
          raise "Missing PKCE verifier" if form[:code_verifier].blank?
          result.merge!("refresh_token" => "local-refresh", "scope" => ReservasArc::LeadConversation::GMAIL_SCOPES.join(" "))
        end
        result
      when /\/profile\z/
        { "emailAddress" => "arenalrafting@gmail.com" }
      when /\/messages\/abc\?format=metadata\z/
        headers = { "Message-ID" => "<parent@example.test>", "Subject" => "Prueba interna",
          "From" => "reservas-interno@example.test" }.map { |name, value| { "name" => name, "value" => value } }
        { "threadId" => "abc", "payload" => { "headers" => headers } }
      when /\/messages\/send\z/
        sends << json
        raise ReservasArc::LeadConversation::Error if timeout
        { "id" => "def", "threadId" => "abc" }
      when /\/threads\/abc\?format=(?:full|metadata)/
        full = url.end_with?("format=full")
        raise ReservasArc::LeadConversation::AccessDenied if full && metadata_only
        messages = [["abc", "arenalrafting@gmail.com"], ["bcd", "reservas-interno@example.test"],
          ["def", "reservas-interno@example.test"], ["f00", "other@example.test"]].map do |id, to|
          { "id" => id, "threadId" => "abc", "labelIds" => ["SENT"], "internalDate" => "1796501333000",
            "payload" => { "headers" => [{ "name" => "From", "value" => "ARC <arenalrafting@gmail.com>" },
              { "name" => "To", "value" => to }, { "name" => "Subject", "value" => "Re: Prueba interna" }] } }
        end
        if full
          messages[1]["payload"]["mimeType"] = "multipart/alternative"
          messages[1]["payload"]["parts"] = [
            { "mimeType" => "text/html", "body" => { "data" => Base64.urlsafe_encode64(
              "<p>Texto original desde Gmail.<br>Segunda línea.</p><script>NO MOSTRAR</script>") } },
            { "mimeType" => "text/plain", "filename" => "separate.txt", "body" => {
              "data" => Base64.urlsafe_encode64("No adjuntar este archivo") } }
          ]
        end
        if customer_replies
          customer = "reservas-interno@example.test"
          messages.concat([
            ["abf", "abc", customer, ["INBOX"], "Olá, ainda há vagas para amanhã?"],
            ["ace", "abc", customer, [], "ありがとうございます。"],
            ["aef", "abc", "other@example.test", ["INBOX"], "Mensaje ajeno"],
            ["acf", "def", customer, ["INBOX"], "Mensaje ajeno"],
            ["add", "abc", customer, ["DRAFT"], "Mensaje ajeno"]
          ].map do |id, thread, from, labels, body|
            { "id" => id, "threadId" => thread, "labelIds" => labels, "internalDate" => "1796501433000",
              "payload" => { "mimeType" => "text/plain", "body" => { "data" => Base64.urlsafe_encode64(body) },
                "headers" => [{ "name" => "From", "value" => from }, { "name" => "Subject", "value" => "Re: Prueba interna" }] } }
          end)
        end
        { "id" => "abc", "messages" => messages }
      else
        raise "Unexpected endpoint in test"
      end
    end
    yield
  ensure
    gateway_class.define_method(:request, original)
    gateway_class.send(:private, :request)
    keys.each { |key| ENV[key] = prior[key] }
  end
end
