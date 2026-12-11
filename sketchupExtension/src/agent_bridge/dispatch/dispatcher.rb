# frozen_string_literal: true

require_relative 'registry'
require_relative 'operation'

module AgentBridge
  module Dispatch
    # Looks a command up, converts its params and runs it. Commands marked
    # `mutates` run inside the context's undo operation.
    class Dispatcher
      # @param context_factory [#call] returns a fresh context per request;
      #   the context must respond to `operation(name) { }`
      def initialize(registry, context_factory)
        @registry = registry
        @context_factory = context_factory
      end

      def call(method_name, raw_params)
        spec = @registry.fetch(method_name)
        context = @context_factory.call
        params = Params.coerce(spec.params, raw_params || {}, context)
        group = spec.group.new(context)
        return invoke(group, spec.name, params) unless spec.mutates

        context.operation("Agent: #{spec.name}") { invoke(group, spec.name, params) }
      end

      private

      def invoke(group, name, params)
        params.empty? ? group.public_send(name) : group.public_send(name, **params)
      end
    end
  end
end
