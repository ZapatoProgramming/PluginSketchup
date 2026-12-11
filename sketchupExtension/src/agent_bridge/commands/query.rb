# frozen_string_literal: true

require_relative 'base'
require_relative '../support/serializer'

module AgentBridge
  module Commands
    # Finding entities and inspecting one in detail.
    class Query < Base
      desc 'Search entities by type, name, tag or material. Looks in the active context, or inside a ' \
           'group/component with within_id; recursive also looks inside nested groups and components. ' \
           'name matches group/component names (case-insensitive substring). Positions and bounds ' \
           'are model coordinates (inside within_id, as placed by that copy).'
      param :type, :enum, optional: true, values: Support::Serializer::TYPE_NAMES
      param :name, :string, optional: true
      param :tag, :string, optional: true
      param :material, :string, optional: true
      param :within_id, :entity_id, optional: true, kind: :container
      param :recursive, :boolean, default: false
      param :limit, :integer, default: 100, min: 1
      param :offset, :integer, default: 0, min: 0
      def find_entities(type:, name:, tag:, material:, within_id:, recursive:, limit:, offset:)
        space.pin(within_id) if within_id
        root = within_id ? within_id.definition.entities : active_entities
        filters = { type: type, name: name, tag: tag, material: material }
        matches = collect(root, recursive).select { |entity| matches?(entity, filters) }
        { total: matches.size, entities: serialize_all(matches.drop(offset).first(limit)) }
      end

      desc 'Full details of one entity: face vertices, holes and slope (degrees from horizontal), ' \
           'edge endpoints and faces, group/component axes, scale and children. Model coordinates, ' \
           'unless the result says coordinates: "local" (inside a component with several copies).'
      param :id, :entity_id
      def get_entity(id:)
        serializer.detail(id)
      end

      private

      # Entities of a collection; with `recursive`, also those inside each
      # nested definition (visited once even if it has many instances).
      def collect(entities, recursive, visited = {})
        entities.each_with_object([]) do |entity, found|
          found << entity
          next unless recursive && container?(entity)

          definition = entity.definition
          next if visited[definition.entityID]

          visited[definition.entityID] = true
          found.concat(collect(definition.entities, true, visited))
        end
      end

      def matches?(entity, filters)
        return false if filters[:type] && Support::Serializer.type_name(entity) != filters[:type]
        return false if filters[:name] && !name_matches?(entity, filters[:name])
        return false if filters[:tag] && entity.layer.name != filters[:tag]
        return false if filters[:material] && !(entity.material && entity.material.name == filters[:material])

        true
      end

      def name_matches?(entity, query)
        return false unless container?(entity)

        needle = query.downcase
        [entity.name, entity.definition.name].any? { |name| name.downcase.include?(needle) }
      end
    end
  end
end
