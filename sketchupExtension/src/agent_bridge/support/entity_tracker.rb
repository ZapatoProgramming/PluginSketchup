# frozen_string_literal: true

module AgentBridge
  module Support
    # Many SketchUp operations (push/pull, follow me, explode, intersect)
    # do not return what they create. This compares the collection before
    # and after the block to find out.
    module EntityTracker
      module_function

      # @param entities [Sketchup::Entities]
      # @return [Array<Sketchup::Entity>] entities created by the block
      def track(entities)
        known = {}
        entities.each { |entity| known[entity.entityID] = true }
        yield
        entities.reject { |entity| known[entity.entityID] }.select(&:valid?)
      end
    end
  end
end
