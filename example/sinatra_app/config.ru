# frozen_string_literal: true

require_relative "config/initializers/database"
require_relative "config/initializers/idempotency"
require_relative "app"

use IdemGuard::Middleware
run BillingApp