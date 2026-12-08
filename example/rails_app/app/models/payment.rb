# frozen_string_literal: true

class Payment < ApplicationRecord
  validates :payment_id, :tenant_id, :idempotency_key, :order_id, :amount, :currency, :status, presence: true
  validates :amount, numericality: { greater_than: 0 }
end