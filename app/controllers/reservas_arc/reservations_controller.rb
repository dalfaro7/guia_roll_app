module ReservasArc
  class ReservationsController < ApplicationController
    before_action :require_admin!

    def index
      @reference = params[:reference].to_s.strip
      @page = (params[:page] || 1).to_i.clamp(1, 2_000)
      scope = Reservation.order(tour_date: :desc, id: :desc)
      scope = scope.matching(@reference) if @reference.present?
      @reservations = scope.offset((@page - 1) * 50).limit(51).to_a
    end

    def show
      @reservation = Reservation.find(params[:id])
      @page = (params[:page] || 1).to_i.clamp(1, 2_000)
      @events = @reservation.events.order(occurred_at: :desc, id: :desc).offset((@page - 1) * 50).limit(51).to_a
    end
  end
end
