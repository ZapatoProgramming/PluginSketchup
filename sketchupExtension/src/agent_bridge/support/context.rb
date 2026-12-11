# frozen_string_literal: true

require_relative '../protocol/errors'
require_relative '../dispatch/operation'
require_relative 'entity_lookup'
require_relative 'serializer'
require_relative 'space'

module AgentBridge
  module Support
    # Everything a command needs for one request. The model is looked up
    # lazily so that commands such as `ping` work with no model open.
    class Context
      attr_reader :units, :registry

      def initialize(units:, registry:)
        @units = units
        @registry = registry
      end

      # @raise [Protocol::NoModel]
      def model
        Sketchup.active_model || raise(Protocol::NoModel)
      end

      def lookup
        @lookup ||= EntityLookup.new(model)
      end

      # Model (world) coordinates for this request; see Space.
      def space
        @space ||= Space.new(model)
      end

      def serializer
        @serializer ||= Serializer.new(units, -> { space })
      end

      def operation(name, &block)
        Dispatch::Operation.run(model, name, &block)
      end
    end
  end
end
