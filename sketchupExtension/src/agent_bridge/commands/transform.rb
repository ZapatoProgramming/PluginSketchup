# frozen_string_literal: true

require_relative 'base'

module AgentBridge
  module Commands
    # Move, rotate and scale. All entities in one call must share the same
    # parent (model level, or the inside of the same group/component).
    #
    # Points and vectors are model (world) coordinates even when the
    # entities sit inside a group: the transformation is converted into that
    # group's own axes before it is applied. local: true skips the
    # conversion (needed inside a component that has several copies).
    class Transform < Base
      LOCAL_NOTE = 'Coordinates are model coordinates, also for entities inside groups; local: true ' \
                   'reads them in the axes of the group or component that holds the entities.'

      desc "Move entities by a displacement [dx, dy, dz]. #{LOCAL_NOTE}"
      mutates
      param :ids, :entity_ids, kind: :drawing
      param :vector, :displacement
      param :local, :boolean, default: false
      def move_entities(ids:, vector:, local:)
        apply(ids, Geom::Transformation.translation(vector), local)
      end

      desc 'Rotate entities around the axis that passes through center. Angle in degrees, ' \
           "counter-clockwise when looking down the axis (default axis: vertical). #{LOCAL_NOTE}"
      mutates
      param :ids, :entity_ids, kind: :drawing
      param :center, :point
      param :axis, :vector, default: [0, 0, 1]
      param :angle, :angle
      param :local, :boolean, default: false
      def rotate_entities(ids:, center:, axis:, angle:, local:)
        apply(ids, Geom::Transformation.rotation(center, axis, angle), local)
      end

      desc 'Scale entities from origin, along the model axes. factor is one number (uniform) or ' \
           "[sx, sy, sz]. #{LOCAL_NOTE}"
      mutates
      param :ids, :entity_ids, kind: :drawing
      param :origin, :point
      param :factor, :scale
      param :local, :boolean, default: false
      def scale_entities(ids:, origin:, factor:, local:)
        apply(ids, Geom::Transformation.scaling(origin, *factor), local)
      end

      private

      def apply(entities, transformation, local)
        collection = same_parent!(entities)
        collection.transform_entities(in_context(entities.first.parent, transformation, local), entities)
        { entities: serialize_all(entities.select(&:valid?)) }
      end
    end
  end
end
