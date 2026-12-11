# frozen_string_literal: true

require_relative 'command_group'

module AgentBridge
  module Dispatch
    # Command name -> CommandSpec, built from CommandGroup classes.
    class Registry
      include Enumerable

      def initialize
        @commands = {}
      end

      # @return [self]
      def register(group_class)
        group_class.commands.each do |spec|
          raise ArgumentError, "duplicate command: #{spec.name}" if @commands.key?(spec.name)

          @commands[spec.name] = spec
        end
        self
      end

      # @raise [Protocol::MethodNotFound]
      def fetch(name)
        @commands.fetch(name) do
          raise Protocol::MethodNotFound.new("Method not found: #{name}", data: { method: name })
        end
      end

      def each(&block)
        @commands.each_value(&block)
      end

      def names
        @commands.keys
      end

      def schemas
        map(&:to_schema)
      end
    end
  end
end
