# frozen_string_literal: true

require "json"

module IdemGuard
  module Stores
    class RedisStore
      RELEASE_IF_OWNER_LUA = <<~LUA
        local raw = redis.call("GET", KEYS[1])
        if not raw then
          return 0
        end
        local ok, data = pcall(cjson.decode, raw)
        if not ok or type(data) ~= "table" then
          return 0
        end
        if data["owner_token"] == ARGV[1] then
          return redis.call("DEL", KEYS[1])
        end
        return 0
      LUA

      COMPLETE_IF_OWNER_LUA = <<~LUA
        local raw = redis.call("GET", KEYS[1])
        if not raw then
          return 0
        end
        local ok, data = pcall(cjson.decode, raw)
        if not ok or type(data) ~= "table" then
          return 0
        end
        if data["owner_token"] == ARGV[1] then
          redis.call("SET", KEYS[1], ARGV[2], "EX", tonumber(ARGV[3]))
          return 1
        end
        return 0
      LUA

      # Creates a store backed by the supplied Redis-compatible client.
      #
      # @param redis_client [Object] a client that supports the Redis commands used by this store
      def initialize(redis_client)
        raise ArgumentError, "redis_client cannot be nil" if redis_client.nil?

        @redis = redis_client
      end

      # Reads and decodes the record stored under a key.
      #
      # @param key [String] the Redis key containing the record
      # @return [Hash, nil] the decoded record, or nil when the key does not exist
      def read(key)
        raw = @redis.get(key)
        return nil unless raw

        JSON.parse(raw, symbolize_names: true)
      end

      # Creates a record only if the key does not already exist, with the given expiration.
      #
      # @param key [String] the Redis key to acquire
      # @param record [Hash] the record to store as JSON
      # @param ttl [Numeric] the key's expiration duration in seconds
      # @return [Boolean] true if the key was created, otherwise false
      def acquire(key, record, ttl:)
        payload = JSON.generate(record)
        @redis.set(key, payload, nx: true, ex: ttl.to_i) == true
      end

      # Replaces the record with a completed result only if the caller still owns the key.
      #
      # @param key [String] the Redis key to complete
      # @param owner_token [String] the token identifying the current lock owner
      # @param record [Hash] the completed record to store as JSON
      # @param ttl [Numeric] the completed record's expiration duration in seconds
      # @return [Boolean] true if the record was updated, otherwise false
      def complete(key, owner_token:, record:, ttl:)
        payload = JSON.generate(record)
        @redis.eval(
          COMPLETE_IF_OWNER_LUA,
          keys: [key],
          argv: [owner_token, payload, ttl.to_i]
        ) == 1
      end

      # Deletes a key only if its stored record belongs to the supplied lock owner.
      #
      # @param key [String] the Redis key to release
      # @param owner_token [String] the token identifying the lock owner
      # @return [Boolean] true if the key was deleted, otherwise false
      def release(key, owner_token:)
        @redis.eval(
          RELEASE_IF_OWNER_LUA,
          keys: [key],
          argv: [owner_token]
        ) == 1
      end
    end
  end
end