module ReservasArc
  class ReservationsController < ApplicationController
    before_action :require_admin!

    def index
      @today = Date.current
      @reference = params[:reference].to_s.strip
      @page = (params[:page] || 1).to_i.clamp(1, 2_000)
      @tour_date = selected_tour_date unless params[:scope] == "all" && @reference.present?
      @filters = { reference: @reference.presence, tour_date: @tour_date&.iso8601,
                   scope: ("all" if @tour_date.nil?) }.compact

      scope = Reservation.operational
      scope = scope.where(tour_date: @tour_date) if @tour_date
      scope = scope.matching(@reference) if @reference.present?
      @reservation_count = scope.count
      product = Mapping::TOUR_PRODUCT
      @people_by_product = scope.where.not(commercial_status: "cancelled").group(product)
                                .order(product.asc.nulls_last).sum(:participants)
      @people_total = @people_by_product.values.sum
      reservations = scope.select("reservas_arc_reservations.*", product.as("canonical_product"))
                          .order(product.asc.nulls_last, :tour_date, :tour_time, :id)
                          .offset((@page - 1) * 50).limit(51).to_a
      @has_next_page = reservations.size > 50
      @product_groups = reservations.first(50).group_by(&:canonical_product)
    end

    def show
      @reservation = Reservation.find(params[:id])
      @filters = params.permit(:reference, :tour_date, :scope).to_h
      @page = (params[:page] || 1).to_i.clamp(1, 2_000)
      @events = @reservation.events.order(occurred_at: :desc, id: :desc).offset((@page - 1) * 50).limit(51).to_a
    end

    private

    def selected_tour_date
      value = params[:tour_date].presence
      value ? Date.iso8601(value) : @today
    rescue ArgumentError, TypeError
      @invalid_date = true
      @today
    end
  end
end
