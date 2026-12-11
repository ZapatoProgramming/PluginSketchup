# frozen_string_literal: true

require_relative 'params'

module AgentBridge
  module Dispatch
    # A command as the registry sees it: which group implements it, how to
    # describe it and which parameters it takes.
    CommandSpec = Struct.new(:name, :group, :description, :mutates, :params) do
      def to_schema
        { name: name, description: description, mutates: mutates, params: params.map(&:to_schema) }
      end
    end

    # Base class for command groups. Commands are declared right above the
    # method that implements them:
    #
    #   desc 'Push/pull a face along its normal.'
    #   mutates
    #   param :face_id,  :entity_id, kind: :face
    #   param :distance, :length
    #   def push_pull(face_id:, distance:)
    #     ...
    #   end
    #
    # The command name is the method name. Methods without `desc` are plain
    # helpers. Parameters arrive already validated and converted.
    class CommandGroup
      class << self
        def commands
          @commands ||= []
        end

        def desc(text)
          pending[:description] = text
        end

        # Marks the next command as modifying the model: it runs as one undo step.
        def mutates
          pending[:mutates] = true
        end

        # @param optional [Boolean] the value is nil when the client omits it
        # @param default [Object] raw value used when the client omits it
        # @param options [Hash] type-specific options (values:, kind:, min:...)
        def param(name, type, default: Params::NONE, optional: false, **options)
          required = !optional && default.equal?(Params::NONE)
          pending_params << ParamSpec.new(name, type, required, default, options)
        end

        private

        def pending
          @pending ||= {}
        end

        def pending_params
          pending[:params] ||= []
        end

        def method_added(method_name)
          super
          return if pending.empty?
          raise ArgumentError, "#{name}##{method_name}: param/mutates declared without desc" unless pending[:description]

          commands << CommandSpec.new(
            method_name.to_s, self, pending[:description], pending.fetch(:mutates, false), pending_params
          )
          @pending = {}
        end
      end

      attr_reader :context

      def initialize(context)
        @context = context
      end
    end
  end
end
