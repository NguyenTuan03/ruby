module JwtService
  ALGORITHM = "HS256".freeze

  def self.decode(token)
    decoded = JWT.decode(token, secret_key, true, algorithm: ALGORITHM)[0]
    HashWithIndifferentAccess.new(decoded)
  end

  def self.encode(payload, exp: 1.minute.from_now)
    payload_with_exp = payload.merge(exp: exp.to_i)
    JWT.encode(payload_with_exp, secret_key, ALGORITHM)
  end

  def self.secret_key
    ENV.fetch("JWT_SECRET") do
      Rails.application.credentials.secret_key_base || Rails.application.secret_key_base
    end
  end

  private_class_method :secret_key
end
