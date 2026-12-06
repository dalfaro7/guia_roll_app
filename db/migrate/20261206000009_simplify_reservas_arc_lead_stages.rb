class SimplifyReservasArcLeadStages < ActiveRecord::Migration[8.1]
  def up
    change_column_null :reservas_arc_lead_activities, :actor_id, true

    execute <<~SQL
      WITH first_replies AS (
        SELECT lead_id, MIN(sent_at) AS sent_at
        FROM reservas_arc_lead_replies WHERE status = 'sent'
        GROUP BY lead_id
      ), candidates AS (
        SELECT leads.id, leads.stage
        FROM reservas_arc_leads leads
        LEFT JOIN first_replies replies ON replies.lead_id = leads.id
        WHERE leads.stage IN ('qualified', 'follow_up')
           OR (leads.stage = 'new' AND replies.sent_at IS NOT NULL AND NOT EXISTS (
             SELECT 1 FROM reservas_arc_lead_activities activity
             WHERE activity.lead_id = leads.id AND activity.created_at >= replies.sent_at
               AND activity.changeset->'stage'->>1 = 'new'
               AND activity.changeset->'stage'->>0 IS NOT NULL
           ))
      ), updated AS (
        UPDATE reservas_arc_leads leads
        SET stage = 'in_progress', updated_at = CURRENT_TIMESTAMP, lock_version = leads.lock_version + 1
        FROM candidates
        WHERE leads.id = candidates.id AND leads.stage = candidates.stage
        RETURNING leads.id, candidates.stage AS previous_stage
      )
      INSERT INTO reservas_arc_lead_activities (lead_id, changeset, note, created_at, updated_at)
      SELECT id, jsonb_build_object('stage', jsonb_build_array(previous_stage, 'in_progress')),
        CASE WHEN previous_stage = 'new' THEN 'Primera respuesta confirmada en Gmail.'
          ELSE 'Etapa anterior conservada en el historial al actualizar el CRM.' END,
        CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
      FROM updated
    SQL
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
