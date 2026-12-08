# frozen_string_literal: true

require "json"
require "securerandom"
require "sinatra/base"
require "time"

class BillingApp < Sinatra::Base
  set :show_exceptions, false
  DB_INSERT_COUNTER = { count: 0 }

  # Sets the default response content type for all requests.
  before do
    content_type :json
  end

  # Returns a basic health status and the configured service name.
  get "/health" do
    JSON.generate({
      status: "ok",
      service: ENV.fetch("SERVICE_NAME", "sinatra-billing-service")
    })
  end

  # Returns payment rows and the number of INSERT statements executed by this process.
  get "/payments" do
    rows = AppDatabase.connection.execute(
      "SELECT id, payment_id, tenant_id, idempotency_key, order_id, amount, currency, status, created_at FROM payments ORDER BY id DESC"
    )

    JSON.generate({
      db_row_count: rows.length,
      actual_insert_calls: DB_INSERT_COUNTER[:count],
      data: rows
    })
  end

  # Creates a payment from the JSON request body and returns the created payment.
  # Invalid JSON, invalid fields, and database constraint violations produce error responses.
  post "/payments" do
    raw_body       = read_json_body
    payload        = JSON.parse(raw_body)
    idem_key       = request.env["HTTP_IDEMPOTENCY_KEY"]
    tenant_id      = request.env["HTTP_X_TENANT_ID"] || "global"
    order_id       = payload.fetch("order_id").to_s
    amount         = Integer(payload.fetch("amount"))
    currency       = payload.fetch("currency", "IDR").to_s
    payment_id     = "pay_#{SecureRandom.hex(6)}"
    created_at     = Time.now.utc.iso8601
    effective_key  = idem_key && !idem_key.strip.empty? ? idem_key.strip : "order:#{order_id}:#{SecureRandom.uuid}"

    DB_INSERT_COUNTER[:count] += 1

    AppDatabase.connection.execute(
      <<~SQL,
        INSERT INTO payments (
          payment_id, tenant_id, idempotency_key, order_id, amount, currency, status, created_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
      SQL
      [payment_id, tenant_id, effective_key, order_id, amount, currency, "captured", created_at]
    )

    payment = {
      payment_id: payment_id,
      tenant_id: tenant_id,
      order_id: order_id,
      amount: amount,
      currency: currency,
      status: "captured",
      created_at: created_at
    }

    status 201
    JSON.generate({ data: payment })
  rescue JSON::ParserError
    status 400
    JSON.generate({ error: "invalid_json", message: "Request body must be valid JSON" })
  rescue KeyError, ArgumentError => e
    status 422
    JSON.generate({ error: "invalid_payload", message: e.message })
  rescue SQLite3::ConstraintException => e
    status 409
    JSON.generate({ error: "duplicate_payment", message: e.message })
  end

  private

  # Reads the request body, rewinding the input stream when supported.
  #
  # @return [String] the request body, or an empty string when no body is available
  def read_json_body
    request.body.rewind if request.body.respond_to?(:rewind)
    body = request.body.read
    return body if body && !body.empty?

    rack_input = request.env["rack.input"]
    rack_input.rewind if rack_input.respond_to?(:rewind)
    rack_input ? rack_input.read.to_s : ""
  end
end