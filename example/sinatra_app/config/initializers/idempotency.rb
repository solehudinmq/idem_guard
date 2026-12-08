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
  # Prefixes generated Redis keys to separate this app's idempotency records.
  config.namespace   = "idem:v1"

  # Releases an in-progress operation's lock after 90 seconds if its worker stops unexpectedly.
  config.lock_ttl    = 90

  # Keeps completed operation results available for 24 hours.
  config.result_ttl  = 86_400

  # Reads the idempotency key from this Rack environment header.
  config.header_name = "HTTP_IDEMPOTENCY_KEY"

  # Uses Redis to persist locks and completed operation results.
  config.store       = IdemGuard::Stores::RedisStore.new(redis_client)
end