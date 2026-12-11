# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_11_000002) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "audit_logs", force: :cascade do |t|
    t.string "action"
    t.bigint "auditable_id"
    t.string "auditable_type"
    t.datetime "created_at", null: false
    t.jsonb "metadata"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.bigint "work_day_id"
    t.index ["user_id"], name: "index_audit_logs_on_user_id"
    t.index ["work_day_id"], name: "index_audit_logs_on_work_day_id"
  end

  create_table "bus_assignments", force: :cascade do |t|
    t.integer "base_cost_cents", default: 0, null: false
    t.bigint "bus_id", null: false
    t.bigint "compensation_assignment_id"
    t.integer "cost_cents", default: 12000, null: false
    t.datetime "created_at", null: false
    t.integer "discount_cents", default: 0, null: false
    t.text "discount_reason"
    t.bigint "driver_id"
    t.boolean "internal_fleet_snapshot"
    t.string "location", null: false
    t.string "outing_variant"
    t.integer "seats_assigned"
    t.string "transport_company_name_snapshot", null: false
    t.bigint "transport_company_snapshot_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "work_day_id", null: false
    t.index ["bus_id", "work_day_id", "location"], name: "one_bus_per_day_and_outing", unique: true
    t.index ["bus_id"], name: "index_bus_assignments_on_bus_id"
    t.index ["compensation_assignment_id"], name: "one_transport_per_driver_payment", unique: true
    t.index ["driver_id"], name: "index_bus_assignments_on_driver_id"
    t.index ["transport_company_snapshot_id"], name: "index_bus_assignments_on_transport_company_snapshot_id"
    t.index ["work_day_id"], name: "index_bus_assignments_on_work_day_id"
    t.check_constraint "base_cost_cents >= 0", name: "bus_assignment_base_cost_nonnegative"
    t.check_constraint "cost_cents = (base_cost_cents - discount_cents)", name: "bus_assignment_cost_matches_discount"
    t.check_constraint "cost_cents >= 0", name: "bus_assignment_cost_nonnegative"
    t.check_constraint "discount_cents >= 0 AND discount_cents <= base_cost_cents", name: "bus_assignment_discount_within_base"
  end

  create_table "buses", force: :cascade do |t|
    t.string "alias"
    t.integer "capacity"
    t.string "company"
    t.datetime "created_at", null: false
    t.string "phone"
    t.string "plate"
    t.string "size_category", null: false
    t.bigint "transport_company_id", null: false
    t.datetime "updated_at", null: false
    t.string "vehicle_kind", default: "bus", null: false
    t.index ["transport_company_id"], name: "index_buses_on_transport_company_id"
    t.check_constraint "size_category::text = 'small'::text AND capacity >= 1 AND capacity <= 15 OR size_category::text = 'large'::text AND capacity >= 20", name: "bus_size_matches_capacity"
    t.check_constraint "vehicle_kind::text = ANY (ARRAY['bus'::character varying::text, 'four_by_four'::character varying::text])", name: "bus_vehicle_kind_valid"
  end

  create_table "compensation_adjustments", force: :cascade do |t|
    t.integer "amount_cents", null: false
    t.bigint "compensation_settlement_id", null: false
    t.datetime "created_at", null: false
    t.bigint "created_by_id", null: false
    t.text "reason", null: false
    t.bigint "source_assignment_id", null: false
    t.datetime "updated_at", null: false
    t.index ["compensation_settlement_id", "source_assignment_id"], name: "one_compensation_adjustment_per_source_week", unique: true
    t.index ["compensation_settlement_id"], name: "index_compensation_adjustments_on_settlement"
    t.index ["created_by_id"], name: "index_compensation_adjustments_on_created_by_id"
    t.index ["source_assignment_id"], name: "index_compensation_adjustments_on_source"
  end

  create_table "compensation_assignments", force: :cascade do |t|
    t.boolean "also_drives", default: false, null: false
    t.boolean "bus_guide", default: false, null: false
    t.boolean "canceled_by_schedule", default: false, null: false
    t.datetime "created_at", null: false
    t.bigint "departure_id", null: false
    t.bigint "driver_id"
    t.bigint "guide_day_id"
    t.bigint "guide_id"
    t.integer "guide_priority_snapshot"
    t.string "pay_category_snapshot"
    t.string "photo_task", default: "none", null: false
    t.datetime "priced_at"
    t.text "pricing_error"
    t.boolean "principal_photographer", default: false, null: false
    t.string "role_code", null: false
    t.string "source", default: "manual", null: false
    t.string "status", default: "planned", null: false
    t.datetime "updated_at", null: false
    t.bigint "updated_by_id"
    t.index ["departure_id", "driver_id"], name: "unique_departure_driver", unique: true, where: "(driver_id IS NOT NULL)"
    t.index ["departure_id", "guide_id"], name: "unique_departure_guide", unique: true, where: "(guide_id IS NOT NULL)"
    t.index ["departure_id"], name: "index_compensation_assignments_on_departure_id"
    t.index ["departure_id"], name: "one_photo_task_per_departure", unique: true, where: "(((photo_task)::text = ANY (ARRAY[('take_and_send'::character varying)::text, ('send_only'::character varying)::text])) AND ((status)::text <> ALL (ARRAY[('canceled'::character varying)::text, ('no_show'::character varying)::text])))"
    t.index ["departure_id"], name: "one_principal_photographer", unique: true, where: "((principal_photographer = true) AND ((status)::text <> ALL (ARRAY[('canceled'::character varying)::text, ('no_show'::character varying)::text])))"
    t.index ["driver_id"], name: "index_compensation_assignments_on_driver_id"
    t.index ["guide_day_id"], name: "index_compensation_assignments_on_guide_day_id"
    t.index ["guide_id"], name: "index_compensation_assignments_on_guide_id"
    t.index ["updated_by_id"], name: "index_compensation_assignments_on_updated_by_id"
    t.check_constraint "(guide_id IS NOT NULL) <> (driver_id IS NOT NULL)", name: "one_compensation_person"
  end

  create_table "compensation_discount_rules", force: :cascade do |t|
    t.string "code", null: false
    t.datetime "created_at", null: false
    t.bigint "created_by_id"
    t.datetime "effective_at", null: false
    t.integer "percent", null: false
    t.datetime "updated_at", null: false
    t.index ["code", "effective_at"], name: "index_compensation_discount_rules_on_code_and_effective_at", unique: true
    t.index ["created_by_id"], name: "index_compensation_discount_rules_on_created_by_id"
    t.check_constraint "percent >= 0 AND percent <= 100", name: "compensation_discount_percent_range"
  end

  create_table "compensation_lines", force: :cascade do |t|
    t.integer "amount_cents", null: false
    t.datetime "applied_at", null: false
    t.string "code", null: false
    t.bigint "compensation_assignment_id", null: false
    t.bigint "compensation_rate_id"
    t.datetime "created_at", null: false
    t.jsonb "details", default: {}, null: false
    t.integer "discount_percent", default: 0, null: false
    t.integer "rate_cents", null: false
    t.datetime "updated_at", null: false
    t.index ["compensation_assignment_id", "code"], name: "one_line_per_compensation_code", unique: true
    t.index ["compensation_assignment_id"], name: "index_compensation_lines_on_assignment"
    t.index ["compensation_rate_id"], name: "index_compensation_lines_on_compensation_rate_id"
  end

  create_table "compensation_rates", force: :cascade do |t|
    t.integer "amount_cents", null: false
    t.string "code", null: false
    t.datetime "created_at", null: false
    t.bigint "created_by_id"
    t.datetime "effective_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code", "effective_at"], name: "index_compensation_rates_on_code_and_effective_at", unique: true
    t.index ["created_by_id"], name: "index_compensation_rates_on_created_by_id"
    t.check_constraint "amount_cents >= 0", name: "compensation_rate_nonnegative"
  end

  create_table "compensation_settlement_items", force: :cascade do |t|
    t.integer "amount_cents", null: false
    t.bigint "compensation_assignment_id", null: false
    t.bigint "compensation_settlement_id", null: false
    t.datetime "created_at", null: false
    t.jsonb "details", default: {}, null: false
    t.datetime "updated_at", null: false
    t.index ["compensation_assignment_id"], name: "index_compensation_settlement_items_on_assignment"
    t.index ["compensation_settlement_id", "compensation_assignment_id"], name: "one_assignment_per_settlement", unique: true
    t.index ["compensation_settlement_id"], name: "index_compensation_settlement_items_on_settlement"
  end

  create_table "compensation_settlements", force: :cascade do |t|
    t.integer "amount_cents", default: 0, null: false
    t.datetime "closed_at"
    t.datetime "created_at", null: false
    t.bigint "driver_id"
    t.bigint "guide_id"
    t.datetime "paid_at"
    t.bigint "paid_by_id"
    t.datetime "updated_at", null: false
    t.date "week_end", null: false
    t.date "week_start", null: false
    t.index ["driver_id", "week_start"], name: "unique_driver_week", unique: true, where: "(driver_id IS NOT NULL)"
    t.index ["driver_id"], name: "index_compensation_settlements_on_driver_id"
    t.index ["guide_id", "week_start"], name: "unique_guide_week", unique: true, where: "(guide_id IS NOT NULL)"
    t.index ["guide_id"], name: "index_compensation_settlements_on_guide_id"
    t.index ["paid_by_id"], name: "index_compensation_settlements_on_paid_by_id"
    t.check_constraint "(guide_id IS NOT NULL) <> (driver_id IS NOT NULL)", name: "one_settlement_person"
  end

  create_table "departures", force: :cascade do |t|
    t.datetime "closed_at"
    t.datetime "created_at", null: false
    t.string "label", null: false
    t.string "location", null: false
    t.datetime "starts_at", null: false
    t.string "status", default: "scheduled", null: false
    t.datetime "updated_at", null: false
    t.bigint "work_day_id", null: false
    t.index ["starts_at"], name: "index_departures_on_starts_at"
    t.index ["work_day_id", "label"], name: "index_departures_on_work_day_id_and_label", unique: true
    t.index ["work_day_id"], name: "index_departures_on_work_day_id"
  end

  create_table "drivers", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.string "payment_mode", default: "none", null: false
    t.string "phone"
    t.bigint "transport_company_id"
    t.datetime "updated_at", null: false
    t.index ["transport_company_id"], name: "index_drivers_on_transport_company_id"
    t.check_constraint "payment_mode::text = ANY (ARRAY['none'::character varying::text, 'per_trip'::character varying::text, 'daily_hg'::character varying::text, 'round_trip'::character varying::text])", name: "driver_payment_mode_valid"
  end

  create_table "guide_activity_changes", force: :cascade do |t|
    t.boolean "active", null: false
    t.bigint "guide_id", null: false
    t.datetime "recorded_at", null: false
    t.index ["guide_id", "recorded_at"], name: "index_guide_activity_changes_on_guide_id_and_recorded_at"
    t.index ["guide_id"], name: "index_guide_activity_changes_on_guide_id"
  end

  create_table "guide_days", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.boolean "day_off_consumed", default: false, null: false
    t.bigint "guide_id", null: false
    t.string "location", default: "Balsa"
    t.boolean "manually_modified"
    t.bigint "modified_by_id"
    t.string "role_primary"
    t.string "role_secondary"
    t.integer "status"
    t.text "status_note"
    t.datetime "updated_at", null: false
    t.bigint "work_day_id", null: false
    t.index ["guide_id"], name: "index_guide_days_on_guide_id"
    t.index ["modified_by_id"], name: "index_guide_days_on_modified_by_id"
    t.index ["work_day_id"], name: "index_guide_days_on_work_day_id"
  end

  create_table "guide_skills", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "guide_id", null: false
    t.bigint "skill_id", null: false
    t.datetime "updated_at", null: false
    t.index ["guide_id", "skill_id"], name: "index_guide_skills_on_guide_id_and_skill_id", unique: true
    t.index ["guide_id"], name: "index_guide_skills_on_guide_id"
    t.index ["skill_id"], name: "index_guide_skills_on_skill_id"
  end

  create_table "guides", force: :cascade do |t|
    t.boolean "active"
    t.datetime "created_at", null: false
    t.integer "day_off_balance", default: 0, null: false
    t.datetime "day_off_balance_updated_at"
    t.integer "fairness_entry_roll_days", default: 0, null: false
    t.date "fairness_started_on"
    t.date "last_priority_change_date"
    t.string "name"
    t.string "pay_category", default: "freelance_regular"
    t.integer "priority"
    t.date "start_date"
    t.integer "total_worked_days"
    t.datetime "updated_at", null: false
  end

  create_table "kayaktalkie_accounts", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.bigint "created_by_id"
    t.datetime "deleted_at"
    t.string "email"
    t.string "encrypted_password", null: false
    t.boolean "location_enabled", default: true, null: false
    t.jsonb "map_area"
    t.string "name", null: false
    t.string "phone", null: false
    t.string "reset_password_digest"
    t.datetime "reset_password_sent_at"
    t.string "role", default: "staff", null: false
    t.datetime "updated_at", null: false
    t.index "lower((email)::text)", name: "unique_kayak_email", unique: true, where: "(email IS NOT NULL)"
    t.index ["created_by_id"], name: "index_kayaktalkie_accounts_on_created_by_id"
    t.index ["deleted_at"], name: "index_kayaktalkie_accounts_on_deleted_at"
    t.index ["phone"], name: "index_kayaktalkie_accounts_on_phone", unique: true
    t.index ["reset_password_digest"], name: "index_kayaktalkie_accounts_on_reset_password_digest", unique: true
    t.check_constraint "length(TRIM(BOTH FROM name)) > 0", name: "kayaktalkie_name"
    t.check_constraint "role::text = ANY (ARRAY['admin'::character varying::text, 'operator'::character varying::text, 'staff'::character varying::text])", name: "kayaktalkie_role"
  end

  create_table "kayaktalkie_field_reports", force: :cascade do |t|
    t.float "accuracy", null: false
    t.string "animal"
    t.string "client_id", null: false
    t.datetime "created_at", null: false
    t.text "description"
    t.bigint "kayaktalkie_account_id", null: false
    t.bigint "kayaktalkie_team_id", null: false
    t.string "kind", null: false
    t.float "latitude", null: false
    t.float "longitude", null: false
    t.datetime "observed_at", null: false
    t.datetime "resolved_at"
    t.bigint "resolved_by_id"
    t.datetime "updated_at", null: false
    t.index ["kayaktalkie_account_id", "client_id"], name: "unique_kayak_report_submission", unique: true
    t.index ["kayaktalkie_account_id"], name: "index_kayaktalkie_field_reports_on_kayaktalkie_account_id"
    t.index ["kayaktalkie_team_id", "resolved_at", "id"], name: "kayak_active_team_reports"
    t.index ["kayaktalkie_team_id"], name: "index_kayaktalkie_field_reports_on_kayaktalkie_team_id"
    t.index ["resolved_by_id"], name: "index_kayaktalkie_field_reports_on_resolved_by_id"
  end

  create_table "kayaktalkie_positions", force: :cascade do |t|
    t.float "accuracy", null: false
    t.datetime "captured_at", null: false
    t.datetime "created_at", null: false
    t.bigint "kayaktalkie_account_id", null: false
    t.float "latitude", null: false
    t.float "longitude", null: false
    t.datetime "received_at", null: false
    t.jsonb "speed_estimate", default: {}, null: false
    t.float "speed_kmh"
    t.jsonb "speed_samples", default: [], null: false
    t.bigint "team_ids_at_capture", default: [], null: false, array: true
    t.datetime "updated_at", null: false
    t.index ["kayaktalkie_account_id"], name: "index_kayaktalkie_positions_on_kayaktalkie_account_id"
    t.index ["kayaktalkie_account_id"], name: "one_kayaktalkie_position", unique: true
  end

  create_table "kayaktalkie_report_deliveries", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "kayaktalkie_field_report_id", null: false
    t.bigint "kayaktalkie_session_id", null: false
    t.string "status", default: "pending", null: false
    t.string "ticket_id"
    t.datetime "updated_at", null: false
    t.index ["kayaktalkie_field_report_id", "kayaktalkie_session_id"], name: "unique_report_push_recipient", unique: true
  end

  create_table "kayaktalkie_sessions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.string "expo_push_token"
    t.bigint "kayaktalkie_account_id", null: false
    t.string "token_digest", null: false
    t.datetime "updated_at", null: false
    t.index ["expo_push_token"], name: "index_kayaktalkie_sessions_on_expo_push_token", unique: true
    t.index ["kayaktalkie_account_id"], name: "index_kayaktalkie_sessions_on_kayaktalkie_account_id"
    t.index ["token_digest"], name: "index_kayaktalkie_sessions_on_token_digest", unique: true
  end

  create_table "kayaktalkie_speed_alerts", force: :cascade do |t|
    t.string "account_name", null: false
    t.datetime "acknowledged_at"
    t.datetime "created_at", null: false
    t.date "day", null: false
    t.datetime "ended_at"
    t.datetime "first_at", null: false
    t.bigint "kayaktalkie_account_id", null: false
    t.datetime "last_at", null: false
    t.float "peak_kmh", null: false
    t.string "source", default: "gps", null: false
    t.bigint "team_ids_at_capture", default: [], null: false, array: true
    t.datetime "updated_at", null: false
    t.index ["day", "first_at"], name: "index_kayaktalkie_speed_alerts_on_day_and_first_at"
    t.index ["kayaktalkie_account_id", "source"], name: "one_open_kayaktalkie_speed_alert_per_source", unique: true, where: "(ended_at IS NULL)"
    t.index ["kayaktalkie_account_id"], name: "index_kayaktalkie_speed_alerts_on_kayaktalkie_account_id"
    t.check_constraint "source::text = ANY (ARRAY['gps'::character varying::text, 'estimated'::character varying::text])", name: "kayaktalkie_speed_alert_source"
  end

  create_table "kayaktalkie_team_memberships", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "kayaktalkie_account_id", null: false
    t.bigint "kayaktalkie_team_id", null: false
    t.datetime "updated_at", null: false
    t.index ["kayaktalkie_account_id", "kayaktalkie_team_id"], name: "unique_kayaktalkie_team_member", unique: true
    t.index ["kayaktalkie_account_id"], name: "index_kayaktalkie_team_memberships_on_kayaktalkie_account_id"
    t.index ["kayaktalkie_team_id"], name: "index_kayaktalkie_team_memberships_on_kayaktalkie_team_id"
  end

  create_table "kayaktalkie_teams", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
  end

  create_table "kayaktalkie_work_zones", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "kayaktalkie_team_id", null: false
    t.float "latitude", null: false
    t.float "longitude", null: false
    t.string "name", limit: 80, null: false
    t.bigint "operator_id", null: false
    t.integer "radius_m", default: 500, null: false
    t.datetime "updated_at", null: false
    t.index ["kayaktalkie_team_id"], name: "index_kayaktalkie_work_zones_on_kayaktalkie_team_id"
    t.index ["operator_id"], name: "index_kayaktalkie_work_zones_on_operator_id"
  end

  create_table "location_slots", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "location"
    t.integer "passengers", default: 0
    t.datetime "updated_at", null: false
    t.bigint "work_day_id", null: false
    t.index ["work_day_id"], name: "index_location_slots_on_work_day_id"
  end

  create_table "manual_day_offs", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "date", null: false
    t.bigint "guide_id", null: false
    t.datetime "updated_at", null: false
    t.index ["guide_id", "date"], name: "index_manual_day_offs_on_guide_id_and_date", unique: true
    t.index ["guide_id"], name: "index_manual_day_offs_on_guide_id"
  end

  create_table "monthly_balances", force: :cascade do |t|
    t.integer "balance"
    t.integer "bus_days"
    t.datetime "created_at", null: false
    t.bigint "guide_id", null: false
    t.date "month"
    t.datetime "updated_at", null: false
    t.integer "worked_days", default: 0, null: false
    t.index ["guide_id"], name: "index_monthly_balances_on_guide_id"
  end

  create_table "office_day_credits", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "date"
    t.text "notes"
    t.bigint "office_employee_id", null: false
    t.string "source"
    t.datetime "updated_at", null: false
    t.boolean "used", default: false, null: false
    t.date "used_on"
    t.index ["office_employee_id"], name: "index_office_day_credits_on_office_employee_id"
  end

  create_table "office_day_off_blocks", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "created_by_id", null: false
    t.date "date", null: false
    t.string "reason", limit: 250
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_office_day_off_blocks_on_created_by_id"
    t.index ["date"], name: "index_office_day_off_blocks_on_date", unique: true
  end

  create_table "office_employee_days", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "date"
    t.string "day_off_source"
    t.boolean "holiday_paid", default: false, null: false
    t.text "notes"
    t.bigint "office_day_credit_id"
    t.bigint "office_employee_id", null: false
    t.bigint "office_vacation_credit_id"
    t.integer "status"
    t.datetime "updated_at", null: false
    t.index ["office_day_credit_id"], name: "index_office_employee_days_on_office_day_credit_id"
    t.index ["office_employee_id"], name: "index_office_employee_days_on_office_employee_id"
    t.index ["office_vacation_credit_id"], name: "index_office_employee_days_on_office_vacation_credit_id"
  end

  create_table "office_employees", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.string "department"
    t.string "name"
    t.integer "restricted_day_off_weekday"
    t.datetime "updated_at", null: false
  end

  create_table "office_holidays", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "date"
    t.boolean "double_pay", default: true, null: false
    t.string "name"
    t.datetime "updated_at", null: false
  end

  create_table "office_overtimes", force: :cascade do |t|
    t.boolean "approved", default: true, null: false
    t.datetime "created_at", null: false
    t.date "date"
    t.integer "minutes", default: 0, null: false
    t.bigint "office_employee_id", null: false
    t.string "reason"
    t.datetime "updated_at", null: false
    t.index ["office_employee_id"], name: "index_office_overtimes_on_office_employee_id"
  end

  create_table "office_vacation_credits", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "date", null: false
    t.text "notes"
    t.bigint "office_employee_id", null: false
    t.string "source", default: "legacy", null: false
    t.datetime "updated_at", null: false
    t.boolean "used", default: false, null: false
    t.date "used_on"
    t.index ["office_employee_id", "date", "source"], name: "idx_office_vacation_credits_unique", unique: true
    t.index ["office_employee_id", "used"], name: "index_office_vacation_credits_on_office_employee_id_and_used"
    t.index ["office_employee_id"], name: "index_office_vacation_credits_on_office_employee_id"
  end

  create_table "reservas_arc_agencies", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.index "lower((name)::text)", name: "index_reservas_arc_agencies_on_lower_name", unique: true
  end

  create_table "reservas_arc_agency_contacts", force: :cascade do |t|
    t.bigint "agency_id", null: false
    t.datetime "created_at", null: false
    t.string "email"
    t.string "name", null: false
    t.string "phone"
    t.datetime "updated_at", null: false
    t.index ["agency_id", "email"], name: "index_reservas_arc_agency_contacts_on_agency_and_email", unique: true
    t.index ["agency_id"], name: "index_reservas_arc_agency_contacts_on_agency_id"
  end

  create_table "reservas_arc_audit_runs", force: :cascade do |t|
    t.timestamptz "recorded_at", default: -> { "now()" }, null: false
    t.text "run_key", null: false
    t.jsonb "summary", null: false
    t.date "tour_date", null: false

    t.unique_constraint ["run_key"], name: "reservas_arc_audit_runs_run_key_key"
  end

  create_table "reservas_arc_execution_logs", primary_key: "run_key", id: :text, force: :cascade do |t|
    t.jsonb "details", null: false
    t.text "process", null: false
    t.timestamptz "recorded_at", default: -> { "now()" }, null: false
    t.text "status", null: false
  end

  create_table "reservas_arc_gmail_authorizations", force: :cascade do |t|
    t.string "client_id", null: false
    t.datetime "created_at", null: false
    t.text "encrypted_refresh_token", null: false
    t.datetime "updated_at", null: false
    t.index ["client_id"], name: "index_reservas_arc_gmail_authorizations_on_client_id", unique: true
  end

  create_table "reservas_arc_incidents", force: :cascade do |t|
    t.jsonb "details", null: false
    t.jsonb "evidence"
    t.text "incident_key", null: false
    t.text "priority", null: false
    t.bigint "reservation_id", null: false
    t.text "status", default: "open", null: false
    t.timestamptz "updated_at", default: -> { "now()" }, null: false

    t.check_constraint "priority = ANY (ARRAY['critical'::text, 'high'::text, 'medium'::text, 'low'::text])", name: "reservas_arc_incidents_priority_check"
    t.check_constraint "status = ANY (ARRAY['open'::text, 'resolved'::text])", name: "reservas_arc_incidents_status_check"
    t.unique_constraint ["reservation_id", "incident_key"], name: "reservas_arc_incidents_reservation_id_incident_key_key"
  end

  create_table "reservas_arc_knowledge_sources", force: :cascade do |t|
    t.string "category", null: false
    t.datetime "created_at", null: false
    t.string "product"
    t.string "title", null: false
    t.datetime "updated_at", null: false
    t.string "url", null: false
    t.index ["url"], name: "index_reservas_arc_knowledge_sources_on_url", unique: true
  end

  create_table "reservas_arc_knowledge_versions", force: :cascade do |t|
    t.datetime "approved_at"
    t.bigint "approved_by_id"
    t.text "content", null: false
    t.string "content_digest", null: false
    t.datetime "created_at", null: false
    t.bigint "source_id", null: false
    t.datetime "updated_at", null: false
    t.index ["approved_by_id"], name: "index_reservas_arc_knowledge_versions_on_approved_by_id"
    t.index ["source_id"], name: "index_reservas_arc_knowledge_versions_on_source_id"
  end

  create_table "reservas_arc_lead_activities", force: :cascade do |t|
    t.bigint "actor_id"
    t.jsonb "changeset", default: {}, null: false
    t.datetime "created_at", null: false
    t.bigint "lead_id", null: false
    t.text "note"
    t.datetime "updated_at", null: false
    t.index ["actor_id"], name: "index_reservas_arc_lead_activities_on_actor_id"
    t.index ["lead_id"], name: "index_reservas_arc_lead_activities_on_lead_id"
  end

  create_table "reservas_arc_lead_messages", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "lead_id", null: false
    t.string "mailbox", null: false
    t.string "message_id", null: false
    t.text "original_body"
    t.boolean "original_body_truncated", default: false, null: false
    t.datetime "received_at", null: false
    t.string "subject"
    t.text "summary"
    t.string "thread_id", null: false
    t.datetime "updated_at", null: false
    t.index ["lead_id"], name: "index_reservas_arc_lead_messages_on_lead_id"
    t.index ["mailbox", "message_id"], name: "idx_arc_lead_messages_gmail_id", unique: true
  end

  create_table "reservas_arc_lead_replies", force: :cascade do |t|
    t.bigint "actor_id"
    t.text "body"
    t.datetime "created_at", null: false
    t.boolean "gmail_body_truncated", default: false, null: false
    t.string "gmail_message_id"
    t.string "gmail_subject"
    t.jsonb "knowledge_version_ids", default: [], null: false
    t.bigint "lead_id", null: false
    t.string "recipient"
    t.datetime "sent_at"
    t.string "status", default: "draft", null: false
    t.datetime "updated_at", null: false
    t.index ["actor_id"], name: "index_reservas_arc_lead_replies_on_actor_id"
    t.index ["lead_id", "gmail_message_id"], name: "idx_arc_replies_gmail_id", unique: true, where: "(gmail_message_id IS NOT NULL)"
    t.index ["lead_id"], name: "index_reservas_arc_lead_replies_on_lead_id"
    t.index ["lead_id"], name: "index_reservas_arc_lead_replies_on_open_lead", unique: true, where: "((status)::text <> 'sent'::text)"
  end

  create_table "reservas_arc_leads", force: :cascade do |t|
    t.bigint "agency_id"
    t.string "channel", null: false
    t.datetime "created_at", null: false
    t.string "email"
    t.datetime "follow_up_at"
    t.string "gmail_mailbox"
    t.string "gmail_thread_id"
    t.integer "lock_version", default: 0, null: false
    t.string "lost_reason"
    t.string "name", null: false
    t.text "notes"
    t.bigint "owner_id"
    t.integer "participants"
    t.string "phone"
    t.string "product"
    t.bigint "reservation_id"
    t.string "stage", default: "new", null: false
    t.date "tour_date"
    t.datetime "updated_at", null: false
    t.text "wetravel_payment_url"
    t.index ["agency_id"], name: "index_reservas_arc_leads_on_agency_id"
    t.index ["gmail_mailbox", "gmail_thread_id"], name: "idx_arc_leads_gmail_thread", unique: true
    t.index ["owner_id"], name: "index_reservas_arc_leads_on_owner_id"
    t.index ["reservation_id"], name: "index_reservas_arc_leads_on_reservation_id"
    t.index ["stage", "follow_up_at"], name: "index_reservas_arc_leads_on_stage_and_follow_up_at"
    t.check_constraint "participants IS NULL OR participants > 0", name: "reservas_arc_leads_positive_participants"
  end

  create_table "reservas_arc_mappings", primary_key: ["kind", "channel", "external_name"], force: :cascade do |t|
    t.text "canonical_name", null: false
    t.text "channel", null: false
    t.text "external_name", null: false
    t.text "kind", null: false
    t.check_constraint "kind = ANY (ARRAY['tour'::text, 'pickup'::text])", name: "reservas_arc_mappings_kind_check"
  end

  create_table "reservas_arc_processed_emails", primary_key: ["mailbox", "message_id", "process"], force: :cascade do |t|
    t.text "mailbox", null: false
    t.text "message_id", null: false
    t.text "process", null: false
    t.timestamptz "recorded_at", default: -> { "now()" }, null: false
    t.bigint "reservation_id"
  end

  create_table "reservas_arc_protocol_versions", primary_key: "version", id: :text, force: :cascade do |t|
    t.boolean "active", default: false, null: false
    t.text "content", null: false
    t.timestamptz "created_at", default: -> { "now()" }, null: false
    t.index ["active"], name: "reservas_arc_protocol_one_active", unique: true, where: "active"
  end

  create_table "reservas_arc_reservation_events", force: :cascade do |t|
    t.text "actor", null: false
    t.text "event_key", null: false
    t.text "kind", null: false
    t.timestamptz "occurred_at", null: false
    t.jsonb "payload", null: false
    t.timestamptz "recorded_at", default: -> { "now()" }, null: false
    t.bigint "reservation_id", null: false

    t.check_constraint "kind = ANY (ARRAY['change'::text, 'cancellation'::text, 'communication'::text, 'verification'::text])", name: "reservas_arc_reservation_events_kind_check"
    t.unique_constraint ["reservation_id", "kind", "event_key"], name: "reservas_arc_reservation_even_reservation_id_kind_event_key_key"
  end

  create_table "reservas_arc_reservations", force: :cascade do |t|
    t.text "agenda_reference"
    t.decimal "amount", precision: 14, scale: 2
    t.timestamptz "booked_at"
    t.text "channel", null: false
    t.text "commercial_origin"
    t.text "commercial_status", default: "unknown", null: false
    t.timestamptz "created_at", default: -> { "now()" }, null: false
    t.text "currency"
    t.text "customer_name"
    t.text "email"
    t.text "email_type"
    t.text "language"
    t.text "notes"
    t.text "origin_reference"
    t.integer "participants"
    t.text "peek_voucher"
    t.text "phone"
    t.text "pickup_place"
    t.time "pickup_time"
    t.text "reference", null: false
    t.jsonb "source_values", default: {}, null: false
    t.text "tour"
    t.date "tour_date"
    t.time "tour_time"
    t.timestamptz "updated_at", default: -> { "now()" }, null: false
    t.text "verification_status", default: "pending", null: false
    t.index ["tour_date"], name: "reservas_arc_tour_date_idx"
    t.check_constraint "amount >= 0::numeric", name: "reservas_arc_reservations_amount_check"
    t.check_constraint "channel = ANY (ARRAY['PEEK'::text, 'VIATOR'::text, 'GYG'::text])", name: "reservas_arc_reservations_channel_check"
    t.check_constraint "commercial_origin = ANY (ARRAY['WEBSITE'::text, 'DIRECT'::text, 'VIATOR'::text, 'GYG'::text, 'ARC_AGENCY'::text, 'UNKNOWN'::text])", name: "reservas_arc_reservations_commercial_origin_check"
    t.check_constraint "length(reference) > 0", name: "reservas_arc_reservations_reference_check"
    t.check_constraint "participants > 0", name: "reservas_arc_reservations_participants_check"
    t.unique_constraint ["channel", "reference"], name: "reservas_arc_reservations_channel_reference_key"
  end

  create_table "roll_note_guide_days", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "guide_day_id", null: false
    t.bigint "roll_note_id", null: false
    t.datetime "updated_at", null: false
    t.index ["guide_day_id"], name: "index_roll_note_guide_days_on_guide_day_id"
    t.index ["roll_note_id", "guide_day_id"], name: "index_roll_note_guide_days_unique", unique: true
    t.index ["roll_note_id"], name: "index_roll_note_guide_days_on_roll_note_id"
  end

  create_table "roll_notes", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "created_by_id", null: false
    t.text "note", null: false
    t.integer "note_type", default: 0, null: false
    t.datetime "updated_at", null: false
    t.bigint "work_day_id", null: false
    t.index ["created_by_id"], name: "index_roll_notes_on_created_by_id"
    t.index ["work_day_id"], name: "index_roll_notes_on_work_day_id"
  end

  create_table "skills", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "name"
    t.datetime "updated_at", null: false
  end

  create_table "slot_skills", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "location_slot_id", null: false
    t.bigint "skill_id", null: false
    t.datetime "updated_at", null: false
    t.index ["location_slot_id"], name: "index_slot_skills_on_location_slot_id"
    t.index ["skill_id"], name: "index_slot_skills_on_skill_id"
  end

  create_table "solid_cable_messages", force: :cascade do |t|
    t.binary "channel", null: false
    t.bigint "channel_hash", null: false
    t.datetime "created_at", null: false
    t.binary "payload", null: false
    t.index ["channel"], name: "index_solid_cable_messages_on_channel"
    t.index ["channel_hash"], name: "index_solid_cable_messages_on_channel_hash"
    t.index ["created_at"], name: "index_solid_cable_messages_on_created_at"
  end

  create_table "solid_cache_entries", force: :cascade do |t|
    t.integer "byte_size", null: false
    t.datetime "created_at", null: false
    t.binary "key", null: false
    t.bigint "key_hash", null: false
    t.binary "value", null: false
    t.index ["byte_size"], name: "index_solid_cache_entries_on_byte_size"
    t.index ["key_hash", "byte_size"], name: "index_solid_cache_entries_on_key_hash_and_byte_size"
    t.index ["key_hash"], name: "index_solid_cache_entries_on_key_hash", unique: true
  end

  create_table "solid_queue_blocked_executions", force: :cascade do |t|
    t.string "concurrency_key", null: false
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "error"
    t.bigint "job_id", null: false
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", force: :cascade do |t|
    t.string "active_job_id"
    t.text "arguments"
    t.string "class_name", null: false
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "finished_at"
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.datetime "scheduled_at"
    t.datetime "updated_at", null: false
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "queue_name", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "hostname"
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.text "metadata"
    t.string "name", null: false
    t.integer "pid", null: false
    t.bigint "supervisor_id"
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.datetime "run_at", null: false
    t.string "task_key", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", force: :cascade do |t|
    t.text "arguments"
    t.string "class_name"
    t.string "command", limit: 2048
    t.datetime "created_at", null: false
    t.text "description"
    t.string "key", null: false
    t.integer "priority", default: 0
    t.string "queue_name"
    t.string "schedule", null: false
    t.boolean "static", default: true, null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.datetime "scheduled_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.string "key", null: false
    t.datetime "updated_at", null: false
    t.integer "value", default: 1, null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "transport_companies", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.boolean "internal_fleet", default: false, null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.string "vehicle_categories", default: ["bus_small", "bus_large"], null: false, array: true
    t.index "lower((name)::text)", name: "unique_transport_company_name", unique: true
  end

  create_table "transport_rates", force: :cascade do |t|
    t.integer "amount_cents", default: 12000, null: false
    t.datetime "created_at", null: false
    t.string "location", null: false
    t.string "size_category", null: false
    t.bigint "transport_company_id", null: false
    t.datetime "updated_at", null: false
    t.string "vehicle_kind", default: "bus", null: false
    t.index ["transport_company_id", "location", "vehicle_kind", "size_category"], name: "one_transport_rate_per_company_outing_vehicle", unique: true
    t.index ["transport_company_id"], name: "index_transport_rates_on_transport_company_id"
    t.check_constraint "amount_cents >= 0", name: "transport_rate_amount_nonnegative"
    t.check_constraint "vehicle_kind::text = 'bus'::text OR vehicle_kind::text = 'four_by_four'::text AND size_category::text = 'small'::text", name: "transport_rate_vehicle_kind_valid"
  end

  create_table "users", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "name"
    t.datetime "remember_created_at"
    t.datetime "reset_password_sent_at"
    t.string "reset_password_token"
    t.integer "role"
    t.boolean "superadmin", default: false, null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
    t.check_constraint "superadmin = false OR role = 1", name: "users_superadmin_requires_admin"
  end

  create_table "voice_channels", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.bigint "kayaktalkie_team_id", null: false
    t.string "name", null: false
    t.string "room_key", null: false
    t.datetime "updated_at", null: false
    t.index ["kayaktalkie_team_id"], name: "index_voice_channels_on_kayaktalkie_team_id"
    t.index ["room_key"], name: "index_voice_channels_on_room_key", unique: true
  end

  create_table "voice_floors", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "expires_at"
    t.string "holder_identity"
    t.string "holder_name"
    t.string "lease_id"
    t.string "room_key", null: false
    t.datetime "updated_at", null: false
    t.index ["room_key"], name: "index_voice_floors_on_room_key", unique: true
  end

  create_table "voice_memberships", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "kayaktalkie_account_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "voice_channel_id", null: false
    t.index ["kayaktalkie_account_id", "voice_channel_id"], name: "unique_voice_membership", unique: true
    t.index ["kayaktalkie_account_id"], name: "index_voice_memberships_on_kayaktalkie_account_id"
    t.index ["voice_channel_id"], name: "index_voice_memberships_on_voice_channel_id"
  end

  create_table "weather_reports", force: :cascade do |t|
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "reported_at", null: false
    t.string "source_name", default: "ChatGPT", null: false
    t.string "source_uid", null: false
    t.string "source_url", null: false
    t.string "title", null: false
    t.datetime "updated_at", null: false
    t.index ["reported_at"], name: "index_weather_reports_on_reported_at"
    t.index ["source_uid"], name: "index_weather_reports_on_source_uid", unique: true
  end

  create_table "work_day_versions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.jsonb "snapshot"
    t.datetime "updated_at", null: false
    t.bigint "work_day_id", null: false
    t.index ["work_day_id"], name: "index_work_day_versions_on_work_day_id"
  end

  create_table "work_days", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "date"
    t.jsonb "drivers_requested_by_location", default: {}, null: false
    t.integer "guides_requested"
    t.datetime "published_at"
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["date"], name: "index_work_days_on_date", unique: true
  end

  add_foreign_key "audit_logs", "users"
  add_foreign_key "audit_logs", "work_days"
  add_foreign_key "bus_assignments", "buses"
  add_foreign_key "bus_assignments", "compensation_assignments"
  add_foreign_key "bus_assignments", "drivers"
  add_foreign_key "bus_assignments", "transport_companies", column: "transport_company_snapshot_id"
  add_foreign_key "bus_assignments", "work_days"
  add_foreign_key "buses", "transport_companies"
  add_foreign_key "compensation_adjustments", "compensation_assignments", column: "source_assignment_id"
  add_foreign_key "compensation_adjustments", "compensation_settlements"
  add_foreign_key "compensation_adjustments", "users", column: "created_by_id"
  add_foreign_key "compensation_assignments", "departures"
  add_foreign_key "compensation_assignments", "drivers"
  add_foreign_key "compensation_assignments", "guide_days"
  add_foreign_key "compensation_assignments", "guides"
  add_foreign_key "compensation_assignments", "users", column: "updated_by_id"
  add_foreign_key "compensation_discount_rules", "users", column: "created_by_id"
  add_foreign_key "compensation_lines", "compensation_assignments"
  add_foreign_key "compensation_lines", "compensation_rates"
  add_foreign_key "compensation_rates", "users", column: "created_by_id"
  add_foreign_key "compensation_settlement_items", "compensation_assignments"
  add_foreign_key "compensation_settlement_items", "compensation_settlements"
  add_foreign_key "compensation_settlements", "drivers"
  add_foreign_key "compensation_settlements", "guides"
  add_foreign_key "compensation_settlements", "users", column: "paid_by_id"
  add_foreign_key "departures", "work_days"
  add_foreign_key "drivers", "transport_companies"
  add_foreign_key "guide_activity_changes", "guides"
  add_foreign_key "guide_days", "guides"
  add_foreign_key "guide_days", "users", column: "modified_by_id"
  add_foreign_key "guide_days", "work_days"
  add_foreign_key "guide_skills", "guides"
  add_foreign_key "guide_skills", "skills"
  add_foreign_key "kayaktalkie_accounts", "kayaktalkie_accounts", column: "created_by_id"
  add_foreign_key "kayaktalkie_field_reports", "kayaktalkie_accounts"
  add_foreign_key "kayaktalkie_field_reports", "kayaktalkie_accounts", column: "resolved_by_id"
  add_foreign_key "kayaktalkie_field_reports", "kayaktalkie_teams"
  add_foreign_key "kayaktalkie_positions", "kayaktalkie_accounts"
  add_foreign_key "kayaktalkie_report_deliveries", "kayaktalkie_field_reports", on_delete: :cascade
  add_foreign_key "kayaktalkie_report_deliveries", "kayaktalkie_sessions", on_delete: :cascade
  add_foreign_key "kayaktalkie_sessions", "kayaktalkie_accounts"
  add_foreign_key "kayaktalkie_speed_alerts", "kayaktalkie_accounts"
  add_foreign_key "kayaktalkie_team_memberships", "kayaktalkie_accounts"
  add_foreign_key "kayaktalkie_team_memberships", "kayaktalkie_teams"
  add_foreign_key "kayaktalkie_work_zones", "kayaktalkie_accounts", column: "operator_id"
  add_foreign_key "kayaktalkie_work_zones", "kayaktalkie_teams"
  add_foreign_key "location_slots", "work_days"
  add_foreign_key "manual_day_offs", "guides"
  add_foreign_key "monthly_balances", "guides"
  add_foreign_key "office_day_credits", "office_employees"
  add_foreign_key "office_day_off_blocks", "users", column: "created_by_id"
  add_foreign_key "office_employee_days", "office_day_credits"
  add_foreign_key "office_employee_days", "office_employees"
  add_foreign_key "office_employee_days", "office_vacation_credits"
  add_foreign_key "office_overtimes", "office_employees"
  add_foreign_key "office_vacation_credits", "office_employees"
  add_foreign_key "reservas_arc_agency_contacts", "reservas_arc_agencies", column: "agency_id"
  add_foreign_key "reservas_arc_incidents", "reservas_arc_reservations", column: "reservation_id", name: "reservas_arc_incidents_reservation_id_fkey"
  add_foreign_key "reservas_arc_knowledge_versions", "reservas_arc_knowledge_sources", column: "source_id"
  add_foreign_key "reservas_arc_knowledge_versions", "users", column: "approved_by_id"
  add_foreign_key "reservas_arc_lead_activities", "reservas_arc_leads", column: "lead_id"
  add_foreign_key "reservas_arc_lead_activities", "users", column: "actor_id"
  add_foreign_key "reservas_arc_lead_messages", "reservas_arc_leads", column: "lead_id"
  add_foreign_key "reservas_arc_lead_replies", "reservas_arc_leads", column: "lead_id"
  add_foreign_key "reservas_arc_lead_replies", "users", column: "actor_id"
  add_foreign_key "reservas_arc_leads", "reservas_arc_agencies", column: "agency_id"
  add_foreign_key "reservas_arc_leads", "reservas_arc_reservations", column: "reservation_id"
  add_foreign_key "reservas_arc_leads", "users", column: "owner_id"
  add_foreign_key "reservas_arc_processed_emails", "reservas_arc_reservations", column: "reservation_id", name: "reservas_arc_processed_emails_reservation_id_fkey"
  add_foreign_key "reservas_arc_reservation_events", "reservas_arc_reservations", column: "reservation_id", name: "reservas_arc_reservation_events_reservation_id_fkey"
  add_foreign_key "roll_note_guide_days", "guide_days"
  add_foreign_key "roll_note_guide_days", "roll_notes"
  add_foreign_key "roll_notes", "users", column: "created_by_id"
  add_foreign_key "roll_notes", "work_days"
  add_foreign_key "slot_skills", "location_slots"
  add_foreign_key "slot_skills", "skills"
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "transport_rates", "transport_companies"
  add_foreign_key "voice_channels", "kayaktalkie_teams"
  add_foreign_key "voice_memberships", "kayaktalkie_accounts"
  add_foreign_key "voice_memberships", "voice_channels"
  add_foreign_key "work_day_versions", "work_days"
end
