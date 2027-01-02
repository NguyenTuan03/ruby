class Rack::Attack
  # Configure cache store (defaults to Rails.cache)
  # Rack::Attack.cache.store = ActiveSupport::Cache::RedisCacheStore.new

  ### 2. Throttles (Rate Limiting) ###
  # General API rate limit: 60 requests per minute per IP
  throttle("api/v1", limit: 60, period: 1.minute) do |req|
    req.ip
  end

  # Strict login/auth rate limit: 5 attempts per 10 seconds per IP
  throttle("api/v1/auth/login", limit: 5, period: 10.seconds) do |req|
    if req.path.start_with?("/api/v1/auth/login") && req.post?
      req.ip
    end
  end

  ### 3. Blocklists (Immediate 403 Forbidden) ###
  blocklist("block-bad-ips") do |req|
    # Example: Block specific IP or check a dynamic list
    req.ip == "1.2.3.4"
  end

  self.throttled_responder = lambda do |request|
    match = request.env["rack.attack.match_data"]
    retry_after = match[:period] - (match[:epoch_time] % match[:period])
    [
      429,
      { "content-type" => "application/json", "retry-after" => retry_after.to_s },
      [{ error: { code: "RATE_LIMITED", message: "Too many requests. Please try again later." } }.to_json]
    ]
  end

end
