# frozen_string_literal: true

require_relative "config/initializers/database"
require_relative "config/initializers/idempotency"
require_relative "app"

# Applies idempotency handling to incoming requests before they reach the app.
use IdemGuard::Middleware
# Starts the Sinatra billing application as the Rack app.
run BillingApp