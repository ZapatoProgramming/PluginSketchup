# frozen_string_literal: true

module AgentBridge
  module Dispatch
    # Wraps a block in a SketchUp undo operation: one undo step on success,
    # nothing left behind on failure.
    module Operation
      module_function

      def run(model, name)
        model.start_operation(name, true)
        begin
          result = yield
        rescue Exception # rubocop:disable Lint/RescueException -- always close the operation
          model.abort_operation
          raise
        end
        model.commit_operation
        result
      end
    end
  end
end
