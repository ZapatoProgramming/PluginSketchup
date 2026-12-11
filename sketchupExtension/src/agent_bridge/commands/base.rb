# frozen_string_literal: true

require_relative '../dispatch/command_group'
require_relative '../support/entity_tracker'
require_relative '../support/proposals'

module AgentBridge
  # One class per domain. Each public method declared with `desc` is a
  # command; see Dispatch::CommandGroup for the declaration syntax.
  module Commands
    # Helpers shared by every command group.
    class Base < Dispatch::CommandGroup
      PROPOSAL_DOC = 'Name of the design proposal this belongs to (e.g. "Propuesta B"). It is stored on ' \
                     'what the call creates, so list_proposals and purge_proposal find it.'

      # Optional proposal parameter of the commands that create groups.
      def self.proposal_param
        param :proposal, :string, optional: true, doc: PROPOSAL_DOC
      end

      private

      # Stores the proposal on a new group, component instance, tag or scene.
      def mark_proposal(entity, proposal)
        Support::Proposals.assign(entity, proposal) if proposal
        entity
      end

      def proposal_needs_group!(proposal, as_group)
        invalid!('proposal is stored on groups: pass as_group: true', param: 'proposal') if proposal && !as_group
      end

      def model
        context.model
      end

      def units
        context.units
      end

      def active_entities
        model.active_entities
      end

      def serializer
        context.serializer
      end

      def serialize(entity)
        entity && serializer.summary(entity)
      end

      def serialize_all(entities)
        entities.map { |entity| serializer.summary(entity) }
      end

      def space
        context.space
      end

      # Drawing commands take model (world) coordinates and fill the active
      # context, which may be a group the user has open for editing.
      def active_point(point)
        point.transform(space.active_to_world.inverse)
      end

      def active_points(points)
        to_active = space.active_to_world.inverse
        points.map { |point| point.transform(to_active) }
      end

      def active_vector(vector)
        vector.transform(space.active_to_world.inverse)
      end

      # `world` expressed in the coordinates of `parent` (where `entities`
      # live). With local: true the client already gave local values.
      def in_context(parent, world, local)
        return world if local

        space.localize(parent, world) || ambiguous!(parent)
      end

      def ambiguous!(definition)
        invalid!(
          "these entities are inside \"#{definition.name}\", which has #{definition.instances.size} copies, so " \
          'model coordinates are ambiguous. Pass local: true and give the values in that component\'s own axes.',
          definition: definition.name
        )
      end

      def track_new_entities(entities, &block)
        Support::EntityTracker.track(entities, &block)
      end

      def require_pro!
        raise Protocol::ProRequired unless Sketchup.is_pro?
      end

      def fail!(message, data = nil)
        raise Protocol::OperationFailed.new(message, data: data)
      end

      def invalid!(message, data = nil)
        raise Protocol::InvalidParams.new(message, data: data)
      end

      # @return [Sketchup::Entities] the collection that holds all of them
      def same_parent!(entities)
        keys = entities.map { |entity| context_key(entity.parent) }.uniq
        invalid!('all entities must belong to the same group, component or model level') unless keys.size == 1

        entities.first.parent.entities
      end

      def in_active_context!(entities)
        active = context_key(active_entities.parent)
        return if entities.all? { |entity| context_key(entity.parent) == active }

        invalid!('entities must be in the active context (the level being edited in SketchUp)')
      end

      # Model or ComponentDefinition -> comparable key.
      def context_key(parent)
        parent.is_a?(Sketchup::Model) ? :model : parent.entityID
      end

      def container?(entity)
        entity.is_a?(Sketchup::Group) || entity.is_a?(Sketchup::ComponentInstance)
      end

      def find_tag!(name)
        model.layers[name] || not_found!('tag', name)
      end

      def find_material!(name)
        model.materials[name] || not_found!('material', name)
      end

      def find_scene!(name)
        model.pages[name] || not_found!('scene', name)
      end

      def find_definition!(name)
        definition = model.definitions[name]
        not_found!('component definition', name) if definition.nil? || definition.group? || definition.image?
        definition
      end

      def not_found!(kind, name)
        raise Protocol::EntityNotFound.new("#{kind} not found: #{name}", data: { kind: kind, name: name })
      end
    end
  end
end
