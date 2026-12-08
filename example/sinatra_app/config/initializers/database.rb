# frozen_string_literal: true

require "fileutils"
require "sqlite3"

module AppDatabase
  DB_PATH = ENV.fetch("SQLITE_DB_PATH", File.expand_path("../../db/payments.sqlite3", __dir__))

  class << self
    # Returns the shared SQLite connection, creating it once in a thread-safe manner.
    #
    # @return [SQLite3::Database] the application database connection
    def connection
      @mutex ||= Mutex.new
      @mutex.synchronize do
        @connection ||= build_connection
      end
    end

    # Closes and clears the shared connection so tests can initialize it again.
    def reset_for_test!
      @mutex ||= Mutex.new
      @mutex.synchronize do
        @connection&.close
        @connection = nil
      end
    end

    private

    # Creates the SQLite database connection, configures it, and ensures the payments table exists.
    #
    # @return [SQLite3::Database] the configured database connection
    def build_connection
      FileUtils.mkdir_p(File.dirname(DB_PATH))
      db = SQLite3::Database.new(DB_PATH)
      db.results_as_hash = true
      db.busy_timeout = 5_000
      db.execute("PRAGMA journal_mode = WAL;")
      db.execute(<<~SQL)
        CREATE TABLE IF NOT EXISTS payments (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          payment_id TEXT NOT NULL UNIQUE,
          tenant_id TEXT NOT NULL,
          idempotency_key TEXT NOT NULL,
          order_id TEXT NOT NULL,
          amount INTEGER NOT NULL,
          currency TEXT NOT NULL,
          status TEXT NOT NULL,
          created_at TEXT NOT NULL,
          UNIQUE(tenant_id, idempotency_key)
        );
      SQL
      db
    end
  end
end