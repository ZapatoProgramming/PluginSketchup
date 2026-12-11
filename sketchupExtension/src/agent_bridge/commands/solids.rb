# frozen_string_literal: true

require_relative 'base'
require_relative 'contacts'

module AgentBridge
  module Commands
    # Solid tools on groups/components that are solids (closed volumes).
    # Union, subtract, intersect, trim and split need SketchUp Pro;
    # outer_shell works in every edition.
    #
    # SketchUp's own methods read backwards (`a.subtract(b)` is b - a), so
    # every command here uses target/tool wording instead.
    #
    # SketchUp answers a solid operation with a new group (new id, and a
    # generic name such as "Diferencia"). The result gets the target's name,
    # tag and material back, and replaced_ids lists the ids that are gone.
    class Solids < Base
      include Contacts

      RESULT_NOTE = 'The result is a new group with a new id; it keeps the target\'s name, tag and ' \
                    'material, and replaced_ids lists the ids that no longer exist.'

      desc "Solid union of target and tool (SketchUp Pro). Both are replaced by the result. #{RESULT_NOTE}"
      mutates
      param :target_id, :entity_id, kind: :container
      param :tool_id, :entity_id, kind: :container
      def solid_union(target_id:, tool_id:)
        solid_operation(target_id, tool_id) { target_id.union(tool_id) }
      end

      desc "Solid subtract: target minus tool (SketchUp Pro). The tool is consumed. #{RESULT_NOTE}"
      mutates
      param :target_id, :entity_id, kind: :container
      param :tool_id, :entity_id, kind: :container
      def solid_subtract(target_id:, tool_id:)
        solid_operation(target_id, tool_id) { tool_id.subtract(target_id) }
      end

      desc "Solid intersect: keeps only the volume shared by target and tool (SketchUp Pro). #{RESULT_NOTE}"
      mutates
      param :target_id, :entity_id, kind: :container
      param :tool_id, :entity_id, kind: :container
      def solid_intersect(target_id:, tool_id:)
        solid_operation(target_id, tool_id) { target_id.intersect(tool_id) }
      end

      desc "Solid trim: cuts tool out of target but keeps the tool (SketchUp Pro). #{RESULT_NOTE}"
      mutates
      param :target_id, :entity_id, kind: :container
      param :tool_id, :entity_id, kind: :container
      def solid_trim(target_id:, tool_id:)
        solid_operation(target_id, tool_id) { tool_id.trim(target_id) }
      end

      desc 'Solid split: splits target and tool into their shared part and both leftovers (SketchUp Pro).'
      mutates
      param :target_id, :entity_id, kind: :container
      param :tool_id, :entity_id, kind: :container
      def solid_split(target_id:, tool_id:)
        require_pro!
        ensure_solids!([target_id, tool_id])
        before = ids_of([target_id, tool_id])
        tag = target_id.layer
        results = Array(target_id.split(tool_id)).compact.select(&:valid?)
        fail!('solid split produced no result') if results.empty?

        results.each { |result| result.layer = tag }
        { results: serialize_all(results), replaced_ids: gone(before) }
      end

      desc 'Outer shell of two or more solids: merges them and removes everything inside. ' \
           'Works in every SketchUp edition. The result is a new group that keeps the first ' \
           'one\'s name, tag and material; replaced_ids lists the ids that no longer exist.'
      mutates
      param :ids, :entity_ids, kind: :container, min: 2
      def outer_shell(ids:)
        ensure_solids!(ids)
        same_parent!(ids)
        before = ids_of(ids)
        looks = looks_of(ids.first)
        result = ids.drop(1).reduce(ids.first) do |shell, other|
          shell.outer_shell(other) || fail!('outer shell failed')
        end
        restore_looks(result, looks)
        { result: serialize(result), replaced_ids: gone(before) }
      end

      desc 'Clash check between groups and components: the given ids (they may sit in different ' \
           'groups) or every group and component in the active context. crossing: pairs that share ' \
           'volume; with SketchUp Pro and two solids, volume is the exact shared volume and ' \
           'exact: true, otherwise only their bounding boxes were compared (exact: false, which can ' \
           'be a false alarm for L-shaped pieces). touching: pairs in contact (boxes meeting within ' \
           'tolerance) without sharing volume. box_overlap_only: pairs whose boxes overlap but whose ' \
           'solids share no volume, such as a piece in the corner of an L. Changes nothing.'
      param :ids, :entity_ids, kind: :container, optional: true, min: 2
      param :tolerance, :length, default: '1mm'
      def check_clashes(ids:, tolerance:)
        pieces = ids ? ids.map { |entity| piece_or_box(entity) } : active_pieces
        report = { checked: pieces.size, crossing: [], touching: [], box_overlap_only: [] }
        pieces.combination(2) do |first, second|
          next if nested?(first.entity, second.entity)

          overlap = overlap_of(first.box, second.box, tolerance)
          next unless overlap

          kind, extra = contact_kind(first, second, overlap, tolerance)
          report[kind] << pair_info(first.entity, second.entity, overlap).merge(extra)
        end
        report
      end

      private

      def solid_operation(target, tool)
        require_pro!
        ensure_solids!([target, tool])
        before = ids_of([target, tool])
        looks = looks_of(target)
        result = yield
        fail!('the solid operation produced no result') unless result

        restore_looks(result, looks)
        { result: serialize(result), replaced_ids: gone(before) }
      end

      # Persistent ids must be read while the entities still exist.
      def ids_of(entities)
        entities.map { |entity| [entity, entity.persistent_id] }
      end

      def gone(before)
        before.reject { |entity, _id| entity.valid? }.map(&:last)
      end

      def looks_of(container)
        name = container.name
        name = container.definition.name if name.empty? && container.is_a?(Sketchup::ComponentInstance)
        { name: name, layer: container.layer, material: container.material,
          proposal: Support::Proposals.of(container) }
      end

      def restore_looks(result, looks)
        result.name = looks[:name]
        result.layer = looks[:layer]
        result.material = looks[:material]
        Support::Proposals.assign(result, looks[:proposal])
      end

      # Where the piece sits; inside a component with several copies its
      # place is ambiguous, so its own box stands in (no exact volume then).
      def piece_or_box(entity)
        piece_of(entity)
      rescue Protocol::InvalidParams
        Piece.new(entity, nil, entity.bounds, shown?(entity))
      end

      def pair_info(first, second, overlap)
        {
          ids: [first.persistent_id, second.persistent_id],
          names: [label(first), label(second)],
          overlap: { min: units.point(overlap[:min]), max: units.point(overlap[:max]) },
          overlap_size: overlap[:size].map { |extent| units.length([extent, 0].max) }
        }
      end

      def ensure_solids!(containers)
        not_solid = containers.reject(&:manifold?)
        return if not_solid.empty?

        fail!('not a solid (it must be a closed volume)', ids: not_solid.map(&:persistent_id))
      end
    end
  end
end
