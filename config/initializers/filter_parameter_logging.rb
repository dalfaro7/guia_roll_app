# Be sure to restart your server when you modify this file.

# Configure parameters to be partially matched (e.g. passw matches password) and filtered from the log file.
# Use this to limit dissemination of sensitive information.
# See the ActiveSupport::ParameterFilter documentation for supported notations and behaviors.
Rails.application.config.filter_parameters += [
  :passw, :email, :secret, :token, :_key, :crypt, :salt, :certificate, :otp, :ssn, :cvv, :cvc
]

Rails.application.config.filter_parameters += [:latitude, :longitude, :accuracy, :capturedAt, :speedMps]

Rails.application.config.filter_parameters += [:phone]
Rails.application.config.filter_parameters += [:gmail_reply_body]
Rails.application.config.filter_parameters += [:wetravel_payment_url]
Rails.application.config.filter_parameters += [/\A(?:code|state)\z/]

Rails.application.config.filter_parameters += [:token, :current_password, :password_confirmation]
