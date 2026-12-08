# frozen_string_literal: true

module Api
  module V1
    class PaymentsController < ApplicationController
      def index
        payments = Payment.order(created_at: :desc)
        payments = payments.where(tenant_id: params[:tenant_id]) if params[:tenant_id].present?
        payments = payments.where(order_id: params[:order_id]) if params[:order_id].present?
        payments = payments.where(status: params[:status]) if params[:status].present?

        page     = [params.fetch(:page, 1).to_i, 1].max
        per_page = params.fetch(:per_page, 20).to_i.clamp(1, 100)
        total    = payments.count
        records  = payments.offset((page - 1) * per_page).limit(per_page)

        render json: {
          data: records.map { |payment| serialize_payment(payment) },
          meta: {
            page: page,
            per_page: per_page,
            total: total
          }
        }, status: :ok
      end

      def create
        payload         = parse_json_body
        tenant_id       = request.headers["X-Tenant-Id"].presence || "global"
        idempotency_key = request.headers["Idempotency-Key"]

        payment = PaymentProcessor.call(
          idempotency_key: idempotency_key,
          tenant_id: tenant_id,
          payload: payload
        )

        render json: {
          data: serialize_payment(payment)
        }, status: :created
      rescue JSON::ParserError
        render json: { error: "invalid_json", message: "Request body must be valid JSON" }, status: :bad_request
      rescue KeyError, ArgumentError => e
        render json: { error: "invalid_payload", message: e.message }, status: :unprocessable_entity
      rescue ActiveRecord::RecordNotUnique
        render json: { error: "duplicate_payment", message: "Payment already exists" }, status: :conflict
      rescue IdemGuard::InvalidKeyError => e
        render json: { error: "invalid_idempotency_key", message: e.message }, status: :bad_request
      rescue IdemGuard::ConcurrentRequestError => e
        render json: { error: "idempotency_conflict", message: e.message }, status: :conflict
      rescue IdemGuard::PayloadMismatchError => e
        render json: { error: "idempotency_payload_mismatch", message: e.message }, status: :unprocessable_entity
      end

      private

      def parse_json_body
        raw = request.raw_post
        JSON.parse(raw)
      end

      def serialize_payment(payment)
        if payment.is_a?(Payment)
          {
            id: payment.id,
            payment_id: payment.payment_id,
            tenant_id: payment.tenant_id,
            order_id: payment.order_id,
            amount: payment.amount,
            currency: payment.currency,
            status: payment.status,
            created_at: payment.created_at
          }
        else
          {
            payment_id: payment["payment_id"],
            tenant_id: payment["tenant_id"],
            order_id: payment["order_id"],
            amount: payment["amount"],
            currency: payment["currency"],
            status: payment["status"]
          }
        end
      end
    end
  end
end