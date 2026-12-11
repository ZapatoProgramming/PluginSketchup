# frozen_string_literal: true

module AgentBridge
  module Support
    # The design proposal a group, component instance, tag or scene belongs
    # to, stored as an attribute so it travels with the .skp file.
    module Proposals
      DICTIONARY = 'agent_bridge'
      KEY = 'proposal'

      module_function

      # @param name [String, nil] nil removes the mark
      def assign(entity, name)
        if name
          entity.set_attribute(DICTIONARY, KEY, name)
        else
          entity.delete_attribute(DICTIONARY, KEY) if of(entity)
        end
        entity
      end

      # @return [String, nil]
      def of(entity)
        entity.get_attribute(DICTIONARY, KEY)
      end

      # Every group and component instance in the model, at any depth, with
      # its placement in the model and whether it shows. An instance inside a
      # component with several copies is listed once per copy.
      # @yieldparam container [Sketchup::Group, Sketchup::ComponentInstance]
      # @yieldparam world [Geom::Transformation]
      # @yieldparam shown [Boolean] neither it nor a parent is hidden or on a hidden tag
      def each_container(entities, world = Geom::Transformation.new, shown = true, &block)
        entities.each do |entity|
          next unless entity.is_a?(Sketchup::Group) || entity.is_a?(Sketchup::ComponentInstance)

          placement = world * entity.transformation
          visible = shown && !entity.hidden? && (entity.layer.nil? || entity.layer.visible?)
          block.call(entity, placement, visible)
          each_container(entity.definition.entities, placement, visible, &block)
        end
      end
    end
  end
end
