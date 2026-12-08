# frozen_string_literal: true

module IdemGuard
  # Base class for errors raised by IdemGuard.
  class Error < StandardError; end

  # Raised when an idempotency key is missing or blank.
  class InvalidKeyError < Error; end

  # Raised when a request conflicts with an operation that is already in progress.
  class ConcurrentRequestError < Error; end

  # Raised when an idempotency key is reused with a different payload.
  class PayloadMismatchError < Error; end
end