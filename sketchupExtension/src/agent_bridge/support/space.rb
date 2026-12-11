# frozen_string_literal: true

module AgentBridge
  module Support
    # Model (world) coordinates for everything in the protocol.
    #
    # SketchUp reports positions inside a group or component in that
    # container's own axes. Clients think in model coordinates, so points,
    # vectors and bounds are converted here, in both directions.
    #
    # A definition with several instances has no single place in the model
    # (each copy sits somewhere else), so its world transformation is
    # ambiguous: #to_world returns nil and callers fall back to local
    # coordinates or ask for them explicitly.
    class Space
      def initialize(model)
        @model = model
        @pins = {}
      end

      # Resolves `instance`'s definition through this instance for the rest
      # of the request, even if the definition has other copies (used when a
      # client points at one copy, as find_entities' within_id does).
      def pin(instance)
        @pins[instance.definition.entityID] = instance
      end

      # @param parent [Sketchup::Model, Sketchup::ComponentDefinition]
      #   an entity's `parent`
      # @return [Geom::Transformation, nil] local -> world, nil if ambiguous
      def to_world(parent)
        return Geom::Transformation.new if parent.is_a?(Sketchup::Model)

        path = @model.active_path || []
        index = path.index { |instance| instance.definition == parent }
        return path_transformation(path, index) if index

        instance = @pins[parent.entityID] || sole_instance(parent)
        return nil unless instance

        above = to_world(instance.parent)
        above && above * instance.transformation
      end

      # Transformation that does `world` (expressed in model coordinates) to
      # entities living in `parent`, expressed in parent's own coordinates.
      # @return [Geom::Transformation, nil] nil if parent is ambiguous
      def localize(parent, world)
        placement = to_world(parent)
        placement && placement.inverse * world * placement
      end

      # Local -> world for the active context (what drawing commands fill).
      def active_to_world
        @model.edit_transform
      end

      # World bounding box of `box` (local to a context placed by
      # `transformation`): the 8 corners, transformed.
      # @return [Geom::BoundingBox]
      def self.transform_bounds(box, transformation)
        world = Geom::BoundingBox.new
        return world if box.empty?

        (0..7).each { |corner| world.add(box.corner(corner).transform(transformation)) }
        world
      end

      private

      def sole_instance(definition)
        instances = definition.instances
        instances.size == 1 ? instances.first : nil
      end

      def path_transformation(path, index)
        return @model.edit_transform if index == path.size - 1

        path[0..index].map(&:transformation).reduce(:*)
      end
    end
  end
end
