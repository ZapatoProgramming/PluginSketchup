# frozen_string_literal: true

module AgentBridge
  module Commands
    # Copies of groups and component instances placed in the active context
    # at a given model (world) transformation, wherever the source lives:
    # a wall inside a wing group can be reused at model level. Shared by
    # copy_entities and check_clashes.
    #
    # A mirrored group copy gets the mirror baked into its own geometry, so
    # no negative scale is left in its transformation and every face keeps
    # its outer side out.
    module Copying
      private

      # Where a container sits in the model.
      def world_transformation(container)
        placement = space.to_world(container.parent) || ambiguous_copy!(container.parent)
        placement * container.transformation
      end

      def ambiguous_copy!(definition)
        invalid!(
          "a piece sits inside \"#{definition.name}\", which has #{definition.instances.size} copies, so its " \
          'place in the model is ambiguous. Pass within_id: the id of the copy that holds it.',
          definition: definition.name
        )
      end

      # @param world [Geom::Transformation] the copy's placement in model
      #   coordinates (what its transformation would be at model level)
      # @return [Hash] copy:, faces_reversed: (Integer)
      def copy_to_active(source, world)
        local = space.active_to_world.inverse * world
        reversed = 0
        copy = if source.is_a?(Sketchup::Group)
                 group = group_in_active_context(source)
                 group.transformation = local
                 reversed = bake_mirror!(group) if mirrored?(local)
                 group
               else
                 active_entities.add_instance(source.definition, local)
               end
        copy.name = source.name
        copy.layer = source.layer
        copy.material = source.material
        { copy: copy, faces_reversed: reversed }
      end

      # A unique copy of `group` in the active context. SketchUp copies a
      # group only within its own context, so a group from elsewhere goes
      # through a temporary component that is exploded into a new group.
      def group_in_active_context(group)
        copy = if group.parent == active_entities.parent
                 group.copy
               else
                 group_from_other_context(group)
               end
        copy.make_unique if copy.definition.instances.size > 1
        copy
      end

      def group_from_other_context(group)
        temporary = group.copy
        temporary.make_unique # so to_component leaves the source group alone
        temporary = temporary.to_component
        definition = temporary.definition
        holder = active_entities.add_group
        holder.entities.add_instance(definition, Geom::Transformation.new).explode
        temporary.erase!
        model.definitions.remove(definition) if definition.instances.empty?
        holder
      end

      # Puts a fresh copy on `tag` together with everything inside it, and in
      # `proposal` (none when nil), so it inherits neither from the original.
      # @return [Integer] component copies that needed a definition of their own
      def adopt!(copy, tag, proposal)
        made_unique = tag ? retag!(copy, tag) : 0
        Support::Proposals.assign(copy, proposal)
        clear_marks_inside!(copy)
        made_unique
      end

      # A component copy keeps sharing its definition unless something inside
      # carries another tag; then it gets a definition of its own, since
      # retagging the shared one would retag the original too.
      def retag!(container, tag)
        container.layer = tag
        made_unique = 0
        if container.is_a?(Sketchup::ComponentInstance)
          return 0 unless foreign_tags?(container.definition, tag)

          container.make_unique
          made_unique = 1
        elsif container.definition.instances.size > 1
          container.make_unique
        end
        container.definition.entities.each do |entity|
          next unless entity.is_a?(Sketchup::Drawingelement)

          container?(entity) ? made_unique += retag!(entity, tag) : entity.layer = tag
        end
        made_unique
      end

      def foreign_tags?(definition, tag, seen = {})
        return false if seen[definition]

        seen[definition] = true
        untagged = model.layers[0]
        definition.entities.any? do |entity|
          next false unless entity.is_a?(Sketchup::Drawingelement)

          (entity.layer != untagged && entity.layer != tag) ||
            (container?(entity) && foreign_tags?(entity.definition, tag, seen))
        end
      end

      # The copy carries the proposal; pieces inside it carry none, so purging
      # the original's proposal never reaches into the copy.
      def clear_marks_inside!(container)
        return unless marks_inside?(container.definition)

        if container.definition.instances.size > 1
          return if container.is_a?(Sketchup::ComponentInstance) # shared with the original

          container.make_unique
        end
        container.definition.entities.each do |entity|
          next unless container?(entity)

          Support::Proposals.assign(entity, nil)
          clear_marks_inside!(entity)
        end
      end

      def marks_inside?(definition, seen = {})
        return false if seen[definition]

        seen[definition] = true
        definition.entities.any? do |entity|
          container?(entity) && (Support::Proposals.of(entity) || marks_inside?(entity.definition, seen))
        end
      end

      def mirrored?(transformation)
        m = transformation.to_a
        x = Geom::Vector3d.new(m[0], m[1], m[2])
        y = Geom::Vector3d.new(m[4], m[5], m[6])
        z = Geom::Vector3d.new(m[8], m[9], m[10])
        x.dot(y.cross(z)) < 0
      end

      # Moves the mirror from the group's transformation into its geometry
      # (the model looks the same) and turns back every face whose outer side
      # the mirror turned in. Nested groups get the same treatment.
      # @return [Integer] faces reversed
      def bake_mirror!(group)
        flip = Geom::Transformation.scaling(ORIGIN, -1, 1, 1)
        entities = group.definition.entities
        expected = entities.grep(Sketchup::Face).map { |face| [face, face.normal.transform(flip)] }
        entities.transform_entities(flip, entities.to_a)
        group.transformation = group.transformation * flip

        reversed = expected.count { |face, normal| face.valid? && face.normal.dot(normal) < 0 && reverse_keeping_paint!(face) }
        entities.grep(Sketchup::Group).each do |nested|
          nested.make_unique if nested.definition.instances.size > 1
          reversed += bake_mirror!(nested) if mirrored?(nested.transformation)
        end
        reversed
      end

      # Turns the face so its front side faces out, and keeps the front material
      # on the front side (which reverse! alone does not promise).
      def reverse_keeping_paint!(face)
        front = face.material
        back = face.back_material
        face.reverse!
        face.material = front
        face.back_material = back
        true
      end
    end
  end
end
