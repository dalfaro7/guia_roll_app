module ReservasArc
  class KnowledgeSourcesController < ApplicationController
    before_action :require_admin!
    before_action :set_source, only: [:show, :refresh, :approve]

    def index
      @sources = KnowledgeSource.order(:category, :title)
      @source = KnowledgeSource.new
      version_scope = KnowledgeVersion.order(id: :desc)
      @latest_by_source = version_scope.select("DISTINCT ON (source_id) source_id, id, approved_at")
        .reorder(:source_id, id: :desc).index_by(&:source_id)
      @approved_source_ids = KnowledgeVersion.approved.distinct.pluck(:source_id).to_set
    end

    def show
      @latest = @source.latest_version
      @approved = @source.versions.approved.order(id: :desc).first
      @version = params[:version_id].present? ? @source.versions.find(params[:version_id]) : @latest
    end

    def create
      @source = KnowledgeSource.new(params.require(:knowledge_source).permit(:title, :category, :url, :product))
      @source.url = @source.url.to_s.strip
      if @source.save
        redirect_to reservas_arc_knowledge_source_path(@source), notice: "Fuente registrada. Actualízala desde la web para revisarla."
      else
        redirect_to reservas_arc_knowledge_sources_path, alert: @source.errors.full_messages.to_sentence
      end
    end

    def refresh
      content = KnowledgeWebPage.new.fetch(@source.url)
      version = @source.import!(content)
      notice = version.approved_at? ? "La página coincide con la versión aprobada." : "Versión disponible para revisión."
      redirect_to reservas_arc_knowledge_source_path(@source), notice: notice, status: :see_other
    rescue KnowledgeWebPage::Error => error
      redirect_to reservas_arc_knowledge_source_path(@source), alert: error.message, status: :see_other
    end

    def approve
      version = @source.versions.find(params.require(:version_id))
      accepted = @source.with_lock do
        next false unless version.id == @source.latest_version&.id
        version.reload
        version.update!(approved_by: current_user, approved_at: Time.current) unless version.approved_at?
        true
      end
      if accepted
        redirect_to reservas_arc_knowledge_source_path(@source), notice: "Versión aprobada para los borradores.", status: :see_other
      else
        redirect_to reservas_arc_knowledge_source_path(@source), alert: "Hay una versión más reciente para revisar.", status: :see_other
      end
    end

    private

    def set_source
      @source = KnowledgeSource.find(params[:id])
    end
  end
end
