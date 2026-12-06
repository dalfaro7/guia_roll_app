module Api
  module ReservasArc
    module V1
      class ReservationsController < BaseController
        def index
          scope = reservations_with_product.operational.order(:id)
          if params[:channel].present?
            channel = params[:channel]
            reference = params.require(:reference)
            raise ArgumentError unless %w[PEEK VIATOR GYG].include?(channel) && reference.is_a?(String)

            scope = scope.where(channel: channel, reference: reference.strip)
          elsif params[:reference].present?
            reference = params[:reference]
            raise ArgumentError unless reference.is_a?(String)

            scope = scope.matching(reference.strip)
          end
          scope = scope.where(tour_date: Date.iso8601(params[:tour_date])) if params[:tour_date].present?
          render json: { reservations: page(scope) }
        end

        def show
          render json: reservations_with_product.find(params[:id])
        end

        def history
          events = reservation_model.find(params[:id]).events.order(:occurred_at, :id)
          render json: { events: page(events) }
        end

        def create
          payload = params.require(:reservation)
          attributes = payload.permit(*::ReservasArc::Ingest::FIELDS, source_values: {}).to_h
          reservation = ::ReservasArc::Ingest.call(
            channel: payload.require(:channel), reference: payload.require(:reference),
            event_key: params.require(:event_key), attributes: attributes
          )
          render json: reservations_with_product.find(reservation.id)
        end

        private

        def reservations_with_product
          reservation_model.select("reservas_arc_reservations.*",
            ::ReservasArc::Mapping::TOUR_PRODUCT.as("canonical_product"))
        end

        def reservation_model
          ::ReservasArc::Reservation
        end

      end
    end
  end
end
