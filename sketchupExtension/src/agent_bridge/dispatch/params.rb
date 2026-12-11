# frozen_string_literal: true

require_relative '../protocol/errors'

module AgentBridge
  module Dispatch
    # Declaration of one command parameter. `default` is Params::NONE when
    # the parameter has no default value.
    ParamSpec = Struct.new(:name, :type, :required, :default, :options) do
      def to_schema
        schema = { name: name.to_s, type: type.to_s, required: required }
        schema[:default] = default unless default.equal?(Params::NONE)
        schema.merge(options)
      end
    end

    # Validates raw JSON params against ParamSpecs and converts them into the
    # values commands receive. Each type is a converter registered with
    # `define_type`; converters raise Params::Invalid with a short reason.
    #
    # Pure types live here. SketchUp types (lengths, points, entities...) are
    # registered by support/types.rb.
    module Params
      NONE = Object.new.freeze

      # Raised by converters; becomes a Protocol::InvalidParams.
      class Invalid < StandardError; end

      @converters = {}

      class << self
        # @yieldparam value [Object] raw JSON value (never nil)
        # @yieldparam spec [ParamSpec]
        # @yieldparam context [Object] the request context
        def define_type(name, &converter)
          @converters[name] = converter
        end

        # @return [Hash{Symbol=>Object}] converted values for every spec
        # @raise [Protocol::InvalidParams]
        def coerce(specs, raw, context)
          raise Protocol::InvalidParams, 'params must be an object' unless raw.is_a?(Hash)

          values = raw.each_with_object({}) { |(key, value), out| out[key.to_s] = value }
          reject_unknown!(specs, values)
          specs.each_with_object({}) do |spec, out|
            key = spec.name.to_s
            out[spec.name] = coerce_one(spec, values[key], values.key?(key), context)
          end
        end

        private

        def reject_unknown!(specs, values)
          unknown = values.keys - specs.map { |spec| spec.name.to_s }
          return if unknown.empty?

          raise Protocol::InvalidParams.new("unknown params: #{unknown.join(', ')}", data: { unknown: unknown })
        end

        # A `nullable: true` parameter takes an explicit null as a value of
        # its own (for example "no material"); leaving it out still counts
        # as missing, so it cannot be cleared by accident.
        def coerce_one(spec, value, present, context)
          return nil if value.nil? && present && spec.options[:nullable]

          if value.nil?
            raise invalid(spec, 'is required') if spec.required
            return nil if spec.default.equal?(NONE)

            value = spec.default
          end
          converter_for(spec.type).call(value, spec, context)
        rescue Invalid => e
          raise invalid(spec, e.message)
        end

        def converter_for(type)
          @converters.fetch(type) { raise ArgumentError, "unknown param type: #{type}" }
        end

        def invalid(spec, reason)
          Protocol::InvalidParams.new("#{spec.name} #{reason}", data: { param: spec.name.to_s, reason: reason })
        end
      end

      # Shared range check for numeric types (options :min / :max).
      def self.check_range!(value, spec)
        min = spec.options[:min]
        max = spec.options[:max]
        raise Invalid, "must be >= #{min}" if min && value < min
        raise Invalid, "must be <= #{max}" if max && value > max

        value
      end

      define_type(:string) do |value|
        raise Invalid, 'must be a string' unless value.is_a?(String)

        value
      end

      define_type(:integer) do |value, spec|
        raise Invalid, 'must be an integer' unless value.is_a?(Integer)

        check_range!(value, spec)
      end

      define_type(:number) do |value, spec|
        raise Invalid, 'must be a number' unless value.is_a?(Numeric)

        check_range!(value.to_f, spec)
      end

      define_type(:boolean) do |value|
        raise Invalid, 'must be true or false' unless [true, false].include?(value)

        value
      end

      # List of strings (names of tags, materials...); option min: (default 1).
      define_type(:strings) do |value, spec|
        min = spec.options.fetch(:min, 1)
        raise Invalid, 'must be a list of strings' unless value.is_a?(Array) && value.all? { |item| item.is_a?(String) }
        raise Invalid, "needs at least #{min} item(s)" if value.size < min

        value
      end

      define_type(:enum) do |value, spec|
        allowed = spec.options.fetch(:values)
        raise Invalid, "must be one of: #{allowed.join(', ')}" unless allowed.include?(value)

        value
      end
    end
  end
end
