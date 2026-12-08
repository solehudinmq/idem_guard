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
    # Returns the shared configuration, creating it with defaults on first use.
    #
    # @return [Configuration] the current IdemGuard configuration
    def configuration
      @configuration ||= Configuration.new
    end

    # Yields the shared configuration so callers can customize IdemGuard.
    #
    # @yield [configuration] gives the configuration object to the block
    # @yieldparam configuration [Configuration] the configuration to customize
    # @return [Object] the value returned by the block
    def configure
      yield(configuration)
    end

    # Executes an operation once for an idempotency key and scope, reusing its stored result when available.
    #
    # @param key [String] the idempotency key identifying the operation
    # @param scope [String] the namespace that separates keys for different operations
    # @param payload [Object, nil] optional request data used to detect reuse of a key with different input
    # @param lock_ttl [Numeric] the number of seconds to retain the execution lock
    # @param result_ttl [Numeric] the number of seconds to retain the operation result
    # @yield the operation to run when no stored result is available
    # @return [Object] the operation's result or its previously stored result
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