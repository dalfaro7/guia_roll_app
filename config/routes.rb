Rails.application.routes.draw do
  namespace :reservas_arc, path: "reservasarc" do
    resources :reservations, only: [:index, :show]
    post "gmail/authorize", to: "gmail_authorizations#create", as: :authorize_gmail
    get "gmail/callback", to: "gmail_authorizations#callback", as: :gmail_callback
    resources :knowledge_sources, path: "base-de-conocimiento", only: [:index, :show, :create] do
      post :refresh, on: :member
      post :approve, on: :member
    end
    resources :agencies, path: "agencias", only: [:index, :show] do
      post :add_contact, path: "contactos", on: :member
    end
    resources :leads, except: :destroy do
      resource :agency, path: "agencia", controller: "lead_agencies", only: [:new, :create, :update]
      post :prepare_reply, on: :member
      post :send_reply, on: :member
      post :sync_gmail, on: :member
    end
  end

  namespace :api do
    namespace :reservas_arc, path: "reservasarc" do
      namespace :v1 do
        resources :reservations, only: [:index, :show, :create] do
          get :history, on: :member
          post :events, to: "operations#record_event"
        end
        get "protocol", to: "operations#protocol"
        get "gmail_leads/:message_id", to: "gmail_leads#show"
        post "gmail_leads", to: "gmail_leads#create"
        get "mappings", to: "operations#mappings"
        get "processed_emails", to: "operations#check_email"
        post "processed_emails", to: "operations#mark_email"
        get "incidents", to: "operations#incidents"
        post "incidents", to: "operations#record_incident"
        patch "incidents/:id/resolve", to: "operations#resolve_incident"
        post "audits", to: "operations#record_audit"
        post "executions", to: "operations#record_execution"
      end
    end
  end
  get 'api/map/zones', to: 'kayaktalkie_work_zones#index'
  post 'api/map/zones', to: 'kayaktalkie_work_zones#create'
  patch 'api/map/zones/:id', to: 'kayaktalkie_work_zones#update'
  delete 'api/map/zones/:id', to: 'kayaktalkie_work_zones#destroy'

  post 'api/push/token', to: 'kayaktalkie_push#update'
  delete 'api/push/token', to: 'kayaktalkie_push#destroy'
  get 'api/field_reports/:id', to: 'kayaktalkie_field_reports#show'

  get 'api/field_reports', to: 'kayaktalkie_field_reports#index'
  post 'api/field_reports', to: 'kayaktalkie_field_reports#create'
  post 'api/field_reports/:id/resolve', to: 'kayaktalkie_field_reports#resolve'

  get 'kayaktalkie/password/new', to: 'kayaktalkie_passwords#new', as: :new_kayaktalkie_password
  post 'kayaktalkie/password', to: 'kayaktalkie_passwords#create', as: :kayaktalkie_password
  get 'kayaktalkie/password/edit', to: 'kayaktalkie_passwords#edit', as: :edit_kayaktalkie_password
  patch 'kayaktalkie/password', to: 'kayaktalkie_passwords#update'
  get 'kayaktalkie/profile', to: 'kayaktalkie_profiles#edit', as: :kayaktalkie_profile
  patch 'kayaktalkie/profile', to: 'kayaktalkie_profiles#update'
  get 'kayaktalkie/collaborators', to: 'kayaktalkie_collaborators#index', as: :kayaktalkie_collaborators
  post 'kayaktalkie/collaborators', to: 'kayaktalkie_collaborators#create'
  patch 'kayaktalkie/collaborators/:id', to: 'kayaktalkie_collaborators#update', as: :kayaktalkie_collaborator
  post "tracking/teams", to: "kayaktalkie_dashboard#create_team", as: :tracking_teams
  get 'kayaktalkie/login', to: 'kayaktalkie#new', as: :kayaktalkie_login
  post 'kayaktalkie/login', to: 'kayaktalkie#create'
  get 'kayaktalkie/logout', to: 'kayaktalkie#confirm_logout', as: :confirm_kayaktalkie_logout
  post 'kayaktalkie/logout', to: 'kayaktalkie#destroy', as: :kayaktalkie_logout
  get 'kayaktalkie', to: 'kayaktalkie#show', as: :kayaktalkie
  get 'api/account', to: 'tracking_api#account'
  get "api/map/operators", to: "tracking_api#operators"
  get "api/map/voice", to: "tracking_api#map_voice"
  get 'api/voice/channels', to: 'voice#channels'
  post 'tracking/channels', to: 'kayaktalkie_dashboard#create_channel', as: :tracking_channels
  get 'tracking/accounts/:id/delete', to: 'kayaktalkie_dashboard#confirm_delete', as: :confirm_delete_tracking_account
  delete 'tracking/accounts/:id', to: 'kayaktalkie_dashboard#destroy_account', as: :tracking_account
  patch 'tracking/accounts/:id/channels', to: 'kayaktalkie_dashboard#update_channels', as: :tracking_account_channels
  get "tracking/voice", to: "kayaktalkie_dashboard#voice", as: :tracking_voice
  post "api/voice/join", to: "voice#join"
  get "api/voice/status", to: "voice#status"
  post "api/voice/claim", to: "voice#claim"
  post "api/voice/release", to: "voice#release"
  get "tracking", to: "kayaktalkie_dashboard#index", as: :tracking
  get "tracking/accounts", to: "kayaktalkie_dashboard#accounts", as: :tracking_accounts
  post "tracking/accounts", to: "kayaktalkie_dashboard#create_account"
  post "api/login", to: "tracking_api#login"
  post "api/logout", to: "tracking_api#logout"
  post "api/location/batch", to: "tracking_api#location_batch"
  post "api/location", to: "tracking_api#location"
  post "api/map/area", to: "tracking_api#map_area"
  get "api/me", to: "tracking_api#me"
  get "api/users", to: "tracking_api#users"
  get "api/alerts", to: "tracking_api#alerts"
  post "api/alerts/ack", to: "tracking_api#ack"
  get "api/reports/speed", to: "tracking_api#report"

  get "webhooks/whatsapp", to: "whatsapp_webhooks#verify"
  post "webhooks/whatsapp", to: "whatsapp_webhooks#receive"
  post "webhooks/weather_reports",
       to: "weather_report_imports#create",
       as: :weather_report_import

  get "reportes-rio-balsa",
      to: "weather_reports#index",
      as: :weather_reports
  post "reportes-rio-balsa",
       to: "weather_reports#create"

  resource :whatsapp_test_message, only: [:new, :create] do
    post :check
  end

  get "audit_logs/index"
  get "bus_assignments/create"
  get "bus_assignments/destroy"
  get "buses/index"
  get "buses/show"
  get "buses/new"
  get "buses/edit"

  devise_for :users
  resources :user_roles, only: [:index, :update]

  root "dashboard#index"
  get "dashboard", to: "dashboard#index"

  resources :sara_guides, only: [:index, :new, :create, :edit, :update] do
    patch :toggle_active, on: :member
  end

  resources :guides do
    member do
      # Activa o desactiva un guía.
      # Al activar, Guide inicia automáticamente
      # un nuevo ciclo de fairness.
      patch :toggle_active
    end
  end

  resources :roll_notes, only: [:index, :create, :destroy]

  get "roll", to: "work_days#public_roll", as: :public_roll
  get "programacion/:token/distribucion",
      to: "work_days#public_distribution",
      as: :public_work_day_distribution
  get "programacion/vigente/:token/distribucion",
      to: "work_days#public_current_distribution",
      as: :public_current_distribution

  resources :work_days do
    collection do
      get :sara
      post :create_sara
    end
    resource :compensation, only: [:show], controller: :compensation_work_days
    resources :departures, only: [:update] do
      member { get :confirm_cancel }
    end
    resources :compensation_assignments, only: [:create, :update, :destroy]
    member do
      get :distribution
      get :sara_published
      get :sara_operation
      patch :update_sara_availability
      post :add_sara_guide
      patch :generate_roles

      post :publish
      post :unpublish
      post :reset_roll

      patch :update_availability
      patch :update_roles

      delete :delete_with_reset

      get :locations
      get :available_buses
      get :driver_payment_quote
      post :create_slots
      get :edit_slots

      post :force_assign
      post :assign_sara_guide
      get :preview_force_assign

      post :move_assigned_task_to_roll
    end
  end

  get "compensation_rates/unlock", to: "compensation_rates#unlock", as: :unlock_compensation_rates
  post "compensation_rates/unlock", to: "compensation_rates#verify_key", as: :verify_compensation_rates_key
  resources :compensation_rates, only: [:index, :create]
  resources :compensation_discount_rules, only: [:create]
  resources :compensation_profiles, only: [:index, :update]
  resources :transport_companies, only: [:index, :create, :update]
  resources :transport_companies, only: [:index, :create, :update]
  resources :drivers, only: [:index, :create, :update, :destroy]
  resources :compensation_settlements, only: [:index, :show] do
    post :mark_paid, on: :member
  end
  resources :compensation_reports, only: [:index]

  resources :location_slots do
    member do
      patch :update_skills
    end

    collection do
      patch :update_all
    end
  end

  resources :guide_days, only: [:update]

  get "guide_assignments",
      to: "guide_assignments#index"

  get "day_off_report",
      to: "day_off_report#index"

  post "assign_day_off",
       to: "day_off_report#assign_day_off"

  post "remove_day_off",
       to: "day_off_report#remove_day_off"

  resources :buses
  resources :transport_rates, only: [:index] do
    collection { patch :bulk_update }
  end

  resources :bus_assignments,
            only: [:create, :update, :destroy]

  resources :audit_logs,
            only: [:index]

  resources :office_day_off_blocks, only: [:index, :create, :destroy]

  resources :office_holidays
  resources :office_overtimes

  get "libres-oficina/:token", to: "public_office_calendars#show", as: :public_office_calendar

  resources :office_employee_days do
    collection do
      post :generate_month
    end
  end

  resources :office_day_credits,
            only: [:index, :new, :create, :destroy] do
    collection do
      post :generate_for_month
    end
  end

  resources :office_vacation_credits,
            only: [:index, :new, :create, :destroy]

  get "up" => "rails/health#show",
      as: :rails_health_check
end
