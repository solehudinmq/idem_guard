# frozen_string_literal: true

module IdemGuard
  class Configuration
    # Provides read/write access to these configuration attributes:
    # - store: the storage adapter used to save and retrieve idempotency locks and results
    # - namespace: the prefix added to generated idempotency keys
    # - lock_ttl: how many seconds an in-progress operation's lock is retained
    # - result_ttl: how many seconds a completed operation's result is retained
    # - header_name: the Rack environment key from which middleware reads the idempotency key
    attr_accessor :store, :namespace, :lock_ttl, :result_ttl, :header_name

    # Initializes the configuration with default values.
    def initialize
      @store       = nil
      @namespace   = "idem_guard"
      @lock_ttl    = 120
      @result_ttl  = 86_400
      @header_name = "HTTP_IDEMPOTENCY_KEY"
    end
  end
end