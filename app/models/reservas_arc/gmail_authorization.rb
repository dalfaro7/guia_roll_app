module ReservasArc
  class GmailAuthorization < ApplicationRecord
    self.table_name = "reservas_arc_gmail_authorizations"

    def self.store!(client_id, token)
      upsert({ client_id: client_id, encrypted_refresh_token: encryptor.encrypt_and_sign(token, purpose: client_id) },
        unique_by: :client_id)
    end

    def self.refresh_token(client_id)
      encrypted = where(client_id: client_id).pick(:encrypted_refresh_token)
      encryptor.decrypt_and_verify(encrypted, purpose: client_id) if encrypted
    rescue ActiveSupport::MessageEncryptor::InvalidMessage
      nil
    end

    def self.encryptor
      key = Rails.application.key_generator.generate_key("reservasarc gmail oauth refresh token", 32)
      ActiveSupport::MessageEncryptor.new(key, cipher: "aes-256-gcm", serializer: JSON)
    end
    private_class_method :encryptor
  end
end
