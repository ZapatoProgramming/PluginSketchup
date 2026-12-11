# frozen_string_literal: true

require_relative 'base'
require_relative '../version'

module AgentBridge
  module Commands
    # Health check, self-description and undo.
    class System < Base
      desc 'Health check. Returns the extension and SketchUp versions, whether SketchUp is Pro ' \
           'and the length unit used for plain numbers (protocol_units).'
      def ping
        {
          pong: true,
          version: VERSION,
          sketchup_version: Sketchup.version,
          is_pro: Sketchup.is_pro?,
          protocol_units: units.unit
        }
      end

      desc 'List every command with its description, whether it modifies the model and its parameters.'
      def list_commands
        { commands: context.registry.schemas }
      end

      desc 'Undo the last step in the model. Every command that modifies the model is exactly one step.'
      def undo
        model # fails with no_model when nothing is open
        Sketchup.undo
        { undone: true }
      end
    end
  end
end
