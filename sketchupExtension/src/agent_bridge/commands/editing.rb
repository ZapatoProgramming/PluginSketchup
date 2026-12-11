# frozen_string_literal: true

require_relative 'base'

module AgentBridge
  module Commands
    # Delete and Intersect Faces.
    class Editing < Base
      desc 'Delete entities. Deleting an edge also deletes the faces it bounds.'
      mutates
      param :ids, :entity_ids, kind: :drawing
      def delete_entities(ids:)
        ids.group_by { |entity| context_key(entity.parent) }.each_value do |siblings|
          alive = siblings.select(&:valid?)
          alive.first.parent.entities.erase_entities(alive) unless alive.empty?
        end
        { deleted: ids.size }
      end

      desc 'Intersect Faces: add edges where the given entities cross the targets. Targets default ' \
           'to everything else in the same context ("with model"). Returns the new edges.'
      mutates
      param :ids, :entity_ids, kind: :drawing
      param :with_ids, :entity_ids, kind: :drawing, optional: true
      def intersect_faces(ids:, with_ids:)
        entities = same_parent!(ids)
        targets = with_ids || others_in(entities, ids)
        identity = Geom::Transformation.new
        created = track_new_entities(entities) do
          entities.intersect_with(false, identity, entities, identity, false, (ids + targets).uniq)
        end
        { created: serialize_all(created) }
      end

      private

      def others_in(entities, excluded)
        excluded_ids = excluded.map(&:entityID)
        entities.reject { |entity| excluded_ids.include?(entity.entityID) }
      end
    end
  end
end
