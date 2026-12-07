# frozen_string_literal: true

require "json"
require "rack"
require "stringio"

module IdemGuard
  class Middleware
    DEFAULT_METHODS = %w[POST PUT PATCH DELETE].freeze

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

    def read_raw_body(env)
      input = env["rack.input"]
      return "" unless input

      input.rewind if input.respond_to?(:rewind)
      data = input.read
      input.rewind if input.respond_to?(:rewind)
      data.to_s
    end

    def reset_input!(env, raw_body)
      env["rack.input"] = StringIO.new(raw_body)
      env["CONTENT_LENGTH"] = raw_body.bytesize.to_s
    end

    def resolve_scope(env, req)
      if @scope_resolver
        @scope_resolver.call(env, req)
      else
        service_name = ENV.fetch("SERVICE_NAME", "ruby-service")
        tenant_id    = env["HTTP_X_TENANT_ID"] || "global"
        "#{service_name}:#{req.request_method}:#{req.path}:#{tenant_id}"
      end
    end

    def collect_body(body_proxy)
      chunks = []
      body_proxy.each { |part| chunks << part }
      chunks.join
    end

    def normalize_headers(headers)
      return {} unless headers

      headers.each_with_object({}) do |(k, v), acc|
        key_str = k.to_s
        val_str = v.is_a?(Array) ? v.map(&:to_s).join("\n") : v.to_s
        acc[key_str] = val_str
      end
    end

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