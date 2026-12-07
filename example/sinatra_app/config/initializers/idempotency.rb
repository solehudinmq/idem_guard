# frozen_string_literal: true

require "redis"
require "idem_guard"

ENV["SERVICE_NAME"] ||= "sinatra-billing-service"

redis_client = Redis.new(
  url: ENV.fetch("REDIS_URL", "redis://localhost:6379/0"),
  timeout: 2.0,
  reconnect_attempts: 2
)

IdemGuard.configure do |config|
  config.namespace   = "idem:v1"
  config.lock_ttl    = 90       # Lock lepas otomatis jika worker crash
  config.result_ttl  = 86_400   # Hasil tersimpan 24 jam
  config.header_name = "HTTP_IDEMPOTENCY_KEY"
  config.store       = IdemGuard::Stores::RedisStore.new(redis_client)
end