# frozen_string_literal: true

class PaymentProcessor
  def self.call(idempotency_key:, tenant_id:, payload:)
    new(idempotency_key: idempotency_key, tenant_id: tenant_id, payload: payload).call
  end

  def initialize(idempotency_key:, tenant_id:, payload:)
    @idempotency_key = idempotency_key
    @tenant_id       = tenant_id.presence || "global"
    @payload         = payload
  end

  def call
    order_id = @payload.fetch("order_id").to_s
    amount   = Integer(@payload.fetch("amount"))
    currency = (@payload["currency"] || "IDR").to_s

    IdemGuard.execute(
      @idempotency_key,
      scope: "rails-billing:process_payment:#{@tenant_id}",
      payload: { order_id: order_id, amount: amount, currency: currency }
    ) do
      ActiveRecord::Base.transaction do
        Payment.create!(
          payment_id: "pay_#{SecureRandom.hex(6)}",
          tenant_id: @tenant_id,
          idempotency_key: @idempotency_key,
          order_id: order_id,
          amount: amount,
          currency: currency,
          status: "captured"
        )
      end
    end
  end
end