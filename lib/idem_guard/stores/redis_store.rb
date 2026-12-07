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

      def initialize(redis_client)
        raise ArgumentError, "redis_client cannot be nil" if redis_client.nil?

        @redis = redis_client
      end

      def read(key)
        raw = @redis.get(key)
        return nil unless raw

        JSON.parse(raw, symbolize_names: true)
      end

      def acquire(key, record, ttl:)
        payload = JSON.generate(record)
        @redis.set(key, payload, nx: true, ex: ttl.to_i) == true
      end

      def complete(key, owner_token:, record:, ttl:)
        payload = JSON.generate(record)
        @redis.eval(
          COMPLETE_IF_OWNER_LUA,
          keys: [key],
          argv: [owner_token, payload, ttl.to_i]
        ) == 1
      end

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