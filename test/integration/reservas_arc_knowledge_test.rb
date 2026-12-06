require "test_helper"

class ReservasArcKnowledgeTest < ActionDispatch::IntegrationTest
  setup do
    @admin = User.create!(name: "Knowledge Admin", email: "knowledge-admin@example.test", password: "test-password-32", role: :admin)
    @source = ReservasArc::KnowledgeSource.create!(title: "Política de cancelación de prueba",
      category: "cancellation", url: "https://arenalrafting.com/test-policy/")
    @lead = ReservasArc::Lead.create!(name: "Consulta de prueba", channel: "email")
    @lead.messages.create!(mailbox: "arenalrafting@gmail.com", message_id: "f1", thread_id: "f1", subject: "Refund",
      summary: "How do I request a cancellation and refund?", received_at: Time.current)
  end

  test "operators cannot manage the knowledge base" do
    operator = User.create!(name: "Operator", email: "knowledge-operator@example.test", password: "test-password-32", role: :operador)
    sign_in operator
    get reservas_arc_knowledge_sources_path
    assert_redirected_to root_path
    post refresh_reservas_arc_knowledge_source_path(@source)
    assert_redirected_to root_path
    post approve_reservas_arc_knowledge_source_path(@source), params: { version_id: 1 }
    assert_redirected_to root_path
  end

  test "a refresh stays pending until approved and retains the earlier approved version" do
    sign_in @admin
    get reservas_arc_knowledge_sources_path
    assert_response :success
    initial = @source.import!("Submit a cancellation and refund request in writing.")
    assert_equal initial.id, @source.import!(initial.content).id
    assert_empty context

    post approve_reservas_arc_knowledge_source_path(@source), params: { version_id: initial.id }
    assert_redirected_to reservas_arc_knowledge_source_path(@source)
    assert_equal @admin.id, initial.reload.approved_by_id
    assert_equal [initial.id], context.map { |entry| entry.fetch(:version).id }

    update = @source.import!("Contact reservations and provide your reference for a cancellation or refund request.")
    get reservas_arc_knowledge_source_path(@source)
    assert_select "a", text: "Ver versión aprobada en uso"
    assert_equal [initial.id], context.map { |entry| entry.fetch(:version).id }

    post approve_reservas_arc_knowledge_source_path(@source), params: { version_id: update.id }
    assert_equal [update.id], context.map { |entry| entry.fetch(:version).id }
    post approve_reservas_arc_knowledge_source_path(@source), params: { version_id: initial.id }
    assert_equal [update.id], context.map { |entry| entry.fetch(:version).id }
  end

  test "only the official HTTPS host may be registered" do
    assert_raises(ReservasArc::KnowledgeWebPage::Error) do
      ReservasArc::KnowledgeWebPage.uri!("https://arenalrafting.com.example.test/")
    end
    assert_raises(ReservasArc::KnowledgeWebPage::Error) do
      ReservasArc::KnowledgeWebPage.uri!("https://arenalrafting.com@localhost/")
    end
  end

  private

  def context
    ReservasArc::KnowledgeContext.for(lead: @lead, messages: @lead.messages.to_a)
  end
end
