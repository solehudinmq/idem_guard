# frozen_string_literal: true

require "digest"
require "securerandom"

module IdemGuard
  class DistributedExecutor
    def initialize(config)
      @config = config
    end

    def call(
      key,
      scope: "default",
      payload: nil,
      lock_ttl: @config.lock_ttl,
      result_ttl: @config.result_ttl
    )
      raise InvalidKeyError, "Idempotency key cannot be blank" if key.nil? || key.to_s.strip.empty?

      store = @config.store
      raise Error, "Idempotency store is not configured" unless store

      fingerprint = compute_fingerprint(payload)
      storage_key = build_storage_key(scope, key)
      owner_token = SecureRandom.uuid

      in_progress_record = {
        status: "in_progress",
        owner_token: owner_token,
        fingerprint: fingerprint,
        value: nil
      }

      acquired = store.acquire(storage_key, in_progress_record, ttl: lock_ttl)

      unless acquired
        return handle_existing_record(store, storage_key, key, fingerprint)
      end

      begin
        result = yield

        completed_record = {
          status: "completed",
          owner_token: owner_token,
          fingerprint: fingerprint,
          value: result
        }

        store.complete(storage_key, owner_token: owner_token, record: completed_record, ttl: result_ttl)
        result
      rescue StandardError
        store.release(storage_key, owner_token: owner_token)
        raise
      end
    end

    private

    def build_storage_key(scope, key)
      "#{@config.namespace}:#{scope}:#{key}"
    end

    def compute_fingerprint(payload)
      serialized = CanonicalSerializer.dump(payload)
      return nil if serialized.nil?

      Digest::SHA256.hexdigest(serialized)
    end

    def handle_existing_record(store, storage_key, key, fingerprint)
      existing = store.read(storage_key)
      raise ConcurrentRequestError, "Request with key '#{key}' is currently being processed; please retry" unless existing

      if existing[:fingerprint] && fingerprint && existing[:fingerprint] != fingerprint
        raise PayloadMismatchError, "Idempotency key '#{key}' was already used with a different payload"
      end

      case existing[:status]
      when "in_progress"
        raise ConcurrentRequestError, "Request with key '#{key}' is already in progress"
      when "completed"
        existing[:value]
      else
        raise ConcurrentRequestError, "Request with key '#{key}' is in an unexpected state"
      end
    end
  end
end