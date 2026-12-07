# frozen_string_literal: true

module IdemGuard
  class Configuration
    attr_accessor :store, :namespace, :lock_ttl, :result_ttl, :header_name

    def initialize
      @store       = nil
      @namespace   = "idem_guard"
      @lock_ttl    = 120
      @result_ttl  = 86_400
      @header_name = "HTTP_IDEMPOTENCY_KEY"
    end
  end
end