# frozen_string_literal: true

require "json"
require "rack"
require "stringio"

module IdemGuard
  class Middleware
    DEFAULT_METHODS = %w[POST PUT PATCH DELETE].freeze

    # Wraps a Rack application with idempotency handling for configured HTTP methods.
    #
    # @param app [#call] the downstream Rack application
    # @param config [Configuration] the IdemGuard configuration to use
    # @param methods [Array<String>] HTTP methods that should be checked for idempotency
    # @param scope_resolver [#call, nil] optional callable receiving the Rack environment and request to determine the key scope
    def initialize(
      app,
      config: IdemGuard.configuration,
      methods: DEFAULT_METHODS,
      scope_resolver: nil
    )
      @app            = app
      @config         = config
      @methods        = methods
      @scope_resolver = scope_resolver
      @executor       = DistributedExecutor.new(config)
    end

    # Handles a Rack request, replaying a stored response for a repeated idempotency key.
    #
    # @param env [Hash] the Rack environment for the incoming request
    # @return [Array] a Rack response containing status, headers, and body
    def call(env)
      req = Rack::Request.new(env)
      return @app.call(env) unless @methods.include?(req.request_method)

      idem_key = env[@config.header_name]
      return @app.call(env) if idem_key.nil? || idem_key.strip.empty?

      raw_body = read_raw_body(env)
      reset_input!(env, raw_body)

      scope = resolve_scope(env, req)
      payload = {
        method: req.request_method,
        path: req.path,
        query: req.query_string,
        body: raw_body
      }

      stored_response = @executor.call(idem_key, scope: scope, payload: payload) do
        reset_input!(env, raw_body)
        status, headers, response_body = @app.call(env)
        collected_body = collect_body(response_body)
        response_body.close if response_body.respond_to?(:close)

        {
          status: status.to_i,
          headers: normalize_headers(headers),
          body: collected_body
        }
      end

      [
        stored_response[:status].to_i,
        normalize_headers(stored_response[:headers]),
        [stored_response[:body].to_s]
      ]
    rescue InvalidKeyError => e
      json_error(400, "invalid_idempotency_key", e.message)
    rescue ConcurrentRequestError => e
      json_error(409, "idempotency_conflict", e.message)
    rescue PayloadMismatchError => e
      json_error(422, "idempotency_payload_mismatch", e.message)
    end

    private

    # Reads and rewinds the request body so it can be used and replayed downstream.
    #
    # @param env [Hash] the Rack environment containing the request input
    # @return [String] the request body, or an empty string when no input is present
    def read_raw_body(env)
      input = env["rack.input"]
      return "" unless input

      input.rewind if input.respond_to?(:rewind)
      data = input.read
      input.rewind if input.respond_to?(:rewind)
      data.to_s
    end

    # Replaces the Rack input stream with the supplied body and updates its content length.
    #
    # @param env [Hash] the Rack environment to update
    # @param raw_body [String] the request body to make available to the downstream application
    # @return [String] the assigned content length
    def reset_input!(env, raw_body)
      env["rack.input"] = StringIO.new(raw_body)
      env["CONTENT_LENGTH"] = raw_body.bytesize.to_s
    end

    # Determines the scope used to qualify the request's idempotency key.
    #
    # @param env [Hash] the Rack environment
    # @param req [Rack::Request] the parsed Rack request
    # @return [String] the scope from the configured resolver or the default request context
    def resolve_scope(env, req)
      if @scope_resolver
        @scope_resolver.call(env, req)
      else
        service_name = ENV.fetch("SERVICE_NAME", "ruby-service")
        tenant_id    = env["HTTP_X_TENANT_ID"] || "global"
        "#{service_name}:#{req.request_method}:#{req.path}:#{tenant_id}"
      end
    end

    # Reads all chunks from a Rack response body and joins them into one string.
    #
    # @param body_proxy [#each] the downstream Rack response body
    # @return [String] the concatenated response body
    def collect_body(body_proxy)
      chunks = []
      body_proxy.each { |part| chunks << part }
      chunks.join
    end

    # Converts response header names and values to strings suitable for storage and replay.
    #
    # @param headers [Hash, nil] the response headers to normalize
    # @return [Hash] headers with string keys and values, or an empty hash when headers are nil
    def normalize_headers(headers)
      return {} unless headers

      headers.each_with_object({}) do |(k, v), acc|
        key_str = k.to_s
        val_str = v.is_a?(Array) ? v.map(&:to_s).join("\n") : v.to_s
        acc[key_str] = val_str
      end
    end

    # Builds a JSON Rack response for an IdemGuard error.
    #
    # @param status [Integer] the HTTP status code
    # @param code [String] the machine-readable error code
    # @param message [String] the human-readable error message
    # @return [Array] a Rack response containing the JSON error payload
    def json_error(status, code, message)
      payload = JSON.generate({ error: code, message: message })
      [
        status.to_i,
        {
          "content-type" => "application/json",
          "content-length" => payload.bytesize.to_s
        },
        [payload]
      ]
    end
  end
end