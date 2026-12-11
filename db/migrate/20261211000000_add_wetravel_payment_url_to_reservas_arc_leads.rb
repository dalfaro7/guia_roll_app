class AddWetravelPaymentUrlToReservasArcLeads < ActiveRecord::Migration[8.1]
  def change
    add_column :reservas_arc_leads, :wetravel_payment_url, :text
  end
end
