module Api
  module ReservasArc
    module V1
      class ReservationsController < ActionController::API
        before_action :authenticate_jarvis!

        rescue_from ActiveRecord::RecordNotFound do
          render json: { error: "not_found" }, status: :not_found
        end

        rescue_from ActionController::ParameterMissing, ActiveRecord::RecordInvalid, ArgumentError do
          render json: { error: "invalid_request" }, status: :unprocessable_entity
        end

        rescue_from ::ReservasArc::Ingest::Conflict do
          render json: { error: "reservation_or_event_conflict" }, status: :conflict
        end

        def index
          scope = reservation_model.order(:id)
          scope = scope.matching(params[:reference].strip) if params[:reference].present?
          scope = scope.where(tour_date: Date.iso8601(params[:tour_date])) if params[:tour_date].present?
          render json: { reservations: page(scope) }
        end

        def show
          render json: reservation_model.find(params[:id])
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
          render json: reservation
        end

        private

        def reservation_model
          ::ReservasArc::Reservation
        end

        def page(scope)
          scope.limit((params[:limit] || 100).to_i.clamp(1, 200)).offset(params[:offset].to_i.clamp(0, 100_000))
        end

        def authenticate_jarvis!
          expected = ENV["RESERVAS_ARC_JARVIS_TOKEN"]
          supplied = request.authorization.to_s[/\ABearer (\S+)\z/, 1]
          return if expected.present? && supplied &&
            ActiveSupport::SecurityUtils.secure_compare(expected, supplied)

          head :unauthorized
        end
      end
    end
  end
end
