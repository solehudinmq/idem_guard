# frozen_string_literal: true

class CreatePayments < ActiveRecord::Migration[7.1]
  def change
    create_table :payments do |t|
      t.string :payment_id, null: false
      t.string :tenant_id, null: false
      t.string :idempotency_key, null: false
      t.string :order_id, null: false
      t.integer :amount, null: false
      t.string :currency, null: false, default: "IDR"
      t.string :status, null: false, default: "captured"

      t.timestamps
    end

    add_index :payments, :payment_id, unique: true
    add_index :payments, [:tenant_id, :idempotency_key], unique: true
  end
end