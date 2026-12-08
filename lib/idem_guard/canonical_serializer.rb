# frozen_string_literal: true

require "json"

module IdemGuard
  module CanonicalSerializer
    module_function

    # Recursively converts hashes to a deterministic form by stringifying and sorting keys.
    # Arrays are normalized element by element; other values are returned unchanged.
    #
    # @param obj [Object] the value to normalize
    # @return [Object] the normalized value
    def normalize(obj)
      case obj
      when Hash
        obj.keys.map(&:to_s).sort.each_with_object({}) do |k, acc|
          raw_val = obj.key?(k) ? obj[k] : obj[k.to_sym]
          acc[k] = normalize(raw_val)
        end
      when Array
        obj.map { |item| normalize(item) }
      else
        obj
      end
    end

    # Serializes a value for stable comparison, preserving strings and nil as-is.
    #
    # @param obj [Object, nil] the value to serialize
    # @return [String, nil] the original string, JSON representation, or nil
    def dump(obj)
      return nil if obj.nil?
      return obj if obj.is_a?(String)

      JSON.generate(normalize(obj))
    end
  end
end