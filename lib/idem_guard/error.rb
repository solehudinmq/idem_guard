# frozen_string_literal: true

module IdemGuard
  class Error < StandardError; end
  class InvalidKeyError < Error; end
  class ConcurrentRequestError < Error; end
  class PayloadMismatchError < Error; end
end