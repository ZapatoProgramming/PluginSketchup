# frozen_string_literal: true

require_relative '../protocol/errors'

module AgentBridge
  module Support
    # Resolves the persistent ids clients send into live entities.
    class EntityLookup
      KINDS = {
        face: [Sketchup::Face],
        edge: [Sketchup::Edge],
        group: [Sketchup::Group],
        instance: [Sketchup::ComponentInstance],
        container: [Sketchup::Group, Sketchup::ComponentInstance],
        drawing: [Sketchup::Drawingelement]
      }.freeze

      def initialize(model)
        @model = model
      end

      # @raise [Protocol::EntityNotFound, Protocol::InvalidParams]
      def find(id, kind: nil)
        find_all([id], kind: kind).first
      end

      # Reports every missing id at once.
      # @raise [Protocol::EntityNotFound, Protocol::InvalidParams]
      def find_all(ids, kind: nil)
        entities = ids.map { |id| resolve(id) }
        missing = ids.zip(entities).select { |_id, entity| entity.nil? }.map(&:first)
        unless missing.empty?
          raise Protocol::EntityNotFound.new("Entity not found: #{missing.join(', ')}", data: { ids: missing })
        end

        ids.zip(entities).each { |id, entity| check_kind!(id, entity, kind) } if kind
        entities
      end

      private

      def resolve(id)
        entity = @model.find_entity_by_persistent_id(id)
        entity if entity && entity.valid?
      end

      def check_kind!(id, entity, kind)
        return if KINDS.fetch(kind).any? { |klass| entity.is_a?(klass) }

        raise Protocol::InvalidParams.new(
          "entity #{id} is a #{Serializer.type_name(entity)}, expected #{kind}",
          data: { id: id, expected: kind.to_s }
        )
      end
    end
  end
end
