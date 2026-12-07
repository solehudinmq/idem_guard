# frozen_string_literal: true

require_relative "idem_guard/version"
require_relative "idem_guard/error"
require_relative "idem_guard/configuration"
require_relative "idem_guard/canonical_serializer"
require_relative "idem_guard/stores/redis_store"
require_relative "idem_guard/distributed_executor"
require_relative "idem_guard/middleware"
require_relative "idem_guard/railtie"

module IdemGuard
  class << self
    def configuration
      @configuration ||= Configuration.new
    end

    def configure
      yield(configuration)
    end

    def execute(
      key,
      scope: "default",
      payload: nil,
      lock_ttl: configuration.lock_ttl,
      result_ttl: configuration.result_ttl,
      &block
    )
      DistributedExecutor.new(configuration).call(
        key,
        scope: scope,
        payload: payload,
        lock_ttl: lock_ttl,
        result_ttl: result_ttl,
        &block
      )
    end
  end
end