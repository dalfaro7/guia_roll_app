module Api
  module ReservasArc
    module V1
      class BaseController < ActionController::API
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

        private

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
