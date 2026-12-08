# frozen_string_literal: true

require "digest"
require "securerandom"

module IdemGuard
  class DistributedExecutor
    # Creates an executor that uses the supplied IdemGuard configuration.
    #
    # @param config [Configuration] the configuration providing the store, namespace, and default TTLs
    def initialize(config)
      @config = config
    end

    # Acquires the idempotency lock, runs the operation, and stores its result.
    # If the key already has a completed result, returns that result instead of running the block.
    #
    # @param key [Object] a non-blank key identifying the operation
    # @param scope [String] a namespace separating this key from keys in other operation scopes
    # @param payload [Object, nil] optional request data used to detect reuse with different input
    # @param lock_ttl [Numeric] the lock retention duration in seconds
    # @param result_ttl [Numeric] the completed-result retention duration in seconds
    # @yield the operation to run when this request acquires the lock
    # @return [Object] the operation's result or a previously stored result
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

    # Builds the fully qualified storage key from the configured namespace, scope, and key.
    #
    # @param scope [String] the operation scope
    # @param key [Object] the idempotency key
    # @return [String] the composed storage key
    def build_storage_key(scope, key)
      "#{@config.namespace}:#{scope}:#{key}"
    end

    # Creates a stable SHA-256 fingerprint for a payload.
    #
    # @param payload [Object, nil] the request payload to serialize and fingerprint
    # @return [String, nil] the hexadecimal fingerprint, or nil when the payload serializes to nil
    def compute_fingerprint(payload)
      serialized = CanonicalSerializer.dump(payload)
      return nil if serialized.nil?

      Digest::SHA256.hexdigest(serialized)
    end

    # Resolves a request that could not acquire the lock by reading its existing record.
    #
    # @param store [Object] the configured storage adapter
    # @param storage_key [String] the fully qualified key used to read the record
    # @param key [Object] the idempotency key, used in error messages
    # @param fingerprint [String, nil] the fingerprint of the current request payload
    # @return [Object] the stored result when the matching record is completed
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