class Guide < ApplicationRecord
  has_many :guide_activity_changes, dependent: :destroy
  after_create :record_activity_change
  after_update :record_activity_change, if: :saved_change_to_active?
  after_commit :add_to_open_work_days, on: :create, if: :active?
  after_commit :add_to_open_work_days, on: :update, if: :activated_for_roll?

  has_many :guide_skills, dependent: :destroy
  has_many :skills, through: :guide_skills

  has_many :guide_days, dependent: :destroy
  has_many :compensation_assignments, dependent: :restrict_with_error
  has_many :compensation_settlements, dependent: :restrict_with_error
  has_many :monthly_balances, dependent: :destroy
  has_many :manual_day_offs, dependent: :destroy

  validates :name, presence: true
  validates :priority, presence: true
  validates :pay_category,
            inclusion: { in: %w[salaried freelance_apprentice freelance_regular freelance_invoice] },
            allow_nil: true

  after_commit :reprice_future_compensation,
               on: :update,
               if: :saved_change_to_pay_category_or_priority?

  # Presentation/reporting only: never use this scope for assignment ranking.
  scope :for_operational_reports, -> { where.not(priority: 6) }

  scope :active, -> { where(active: true) }

  # Si cambia la prioridad, los rolls futuros generados
  # deben recalcularse porque la posición del guía puede cambiar.
  after_update :reset_future_generated_days,
               if: :saved_change_to_priority?

  # Al activar un guía se inicia un nuevo ciclo de fairness.
  #
  # Esto NO ocurre al editar nombre, prioridad, skills u otros campos.
  before_update :reset_fairness_when_activated

  # Si por alguna razón se crea un guía ya activo,
  # se inicializa también su ciclo de fairness.
  before_create :set_initial_fairness_started_on

  before_save :update_day_off_balance_timestamp

  def consume_day_off!
    self.day_off_balance ||= 0
    self.day_off_balance -= 1

    save!
  end

  private

  def activated_for_roll?
    active? && saved_change_to_active?
  end

  # Un guía puede activarse después de que ya exista la programación.
  # Debe aparecer disponible en las fechas aún editables sin cambiar
  # silenciosamente una programación publicada.
  def add_to_open_work_days
    WorkDay.where("date >= ?", Date.current)
      .where(status: [:draft, :generated]).find_each do |day|
        day.guide_days.find_or_create_by!(guide_id: id) do |guide_day|
          guide_day.status = :standby
        end
      end
  end

  def saved_change_to_pay_category_or_priority?
    saved_change_to_pay_category? ||
      saved_change_to_priority?
  end

  def reprice_future_compensation
    work_day_ids = compensation_assignments
      .joins(:departure)
      .where("departures.starts_at > ? OR compensation_assignments.pricing_error IS NOT NULL",
        Time.current)
      .distinct
      .pluck("departures.work_day_id")
    WorkDay.where(id: work_day_ids).find_each do |work_day|
      Compensation::RepriceDay.call(work_day, guide: self)
    end
  end

  def record_activity_change
    guide_activity_changes.create!(active: active == true, recorded_at: Time.current)
  end


  # Un cambio de prioridad puede alterar el resultado de rolls
  # futuros que ya fueron generados, por lo que se reinician.
  def reset_future_generated_days
    future_days =
      WorkDay
        .where("date >= ?", Date.current)
        .generated

    future_days.find_each do |day|
      RoleResetService.new(day).call
    end
  end

  # Reinicia el ciclo únicamente cuando ocurre:
  #
  # inactive -> active
  #
  # Desactivar al guía NO borra ni modifica la fecha anterior.
  # Cuando vuelva a activarse se establecerá una nueva fecha.
  def reset_fairness_when_activated
    return unless will_save_change_to_active?
    return unless active?

    self.fairness_started_on = Date.current
    self.fairness_entry_roll_days = average_current_roll_days_for_same_priority_guides
  end

  # Protege el caso en que un Guide sea creado directamente
  # como activo desde consola, seed o algún flujo antiguo.
  def set_initial_fairness_started_on
    return unless active?

    self.fairness_started_on ||= Date.current
    self.fairness_entry_roll_days = average_current_roll_days_for_same_priority_guides
  end

  # Only active guides at the same priority define the entry balance.
  # The entering guide is excluded; a peer without roll work contributes zero.
  def average_current_roll_days_for_same_priority_guides
    peers = Guide.active.where(priority: priority).where.not(id: id).to_a
    return 0 if peers.empty?

    total_roll_days = peers.sum do |peer|
      RollFairnessPolicy.roll_worked_days_for_guide(
        peer,
        before_date: Date.current
      )
    end

    total_roll_days / peers.length
  end

  def update_day_off_balance_timestamp
    return unless will_save_change_to_day_off_balance?

    self.day_off_balance_updated_at = Time.current
  end
end
