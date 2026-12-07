# frozen_string_literal: true

require "json"

module IdemGuard
  module CanonicalSerializer
    module_function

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

    def dump(obj)
      return nil if obj.nil?
      return obj if obj.is_a?(String)

      JSON.generate(normalize(obj))
    end
  end
end