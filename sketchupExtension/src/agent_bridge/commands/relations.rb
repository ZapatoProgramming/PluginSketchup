# frozen_string_literal: true

require_relative 'base'
require_relative 'contacts'

module AgentBridge
  module Commands
    # What touches what: dependencies before replacing a piece, and pieces
    # left in the void.
    class Relations < Base
      include Contacts

      desc 'Groups and components that touch or overlap a given one: what depends on it (cuts, ' \
           'extensions, beams resting on it) and should be updated or hidden with it before it is ' \
           'replaced. crossing: they share volume (with SketchUp Pro and solids volume is exact and ' \
           'exact: true; otherwise only boxes were compared). touching: in contact without sharing ' \
           'volume. box_overlap_only: their boxes overlap but the solids do not, as near an L-shaped ' \
           'piece; look before trusting it. deep: true also looks inside other groups (a beam inside ' \
           'a wing), not only at the top of the active context. Hidden pieces are left out unless ' \
           'include_hidden. within_id: the copy that holds id, when it is inside a component with ' \
           'several copies. Changes nothing.'
      param :id, :entity_id, kind: :container
      param :tolerance, :length, default: '1mm'
      param :deep, :boolean, default: false
      param :include_hidden, :boolean, default: false
      param :within_id, :entity_id, kind: :container, optional: true
      def find_adjacent(id:, tolerance:, deep:, include_hidden:, within_id:)
        space.pin(within_id) if within_id
        target = piece_of(id)
        ancestors = ancestor_definitions(id)
        report = { id: id.persistent_id, name: label(id), crossing: [], touching: [], box_overlap_only: [] }
        seen = {}
        (deep ? all_pieces : active_pieces).each do |other|
          next if other.entity == id || seen[other.entity] || (!include_hidden && !other.shown)
          next if nested?(id, other.entity, ancestors)

          overlap = overlap_of(target.box, other.box, tolerance)
          next unless overlap

          seen[other.entity] = true
          kind, extra = contact_kind(target, other, overlap, tolerance)
          report[kind] << piece_info(other.entity).merge(extra)
        end
        report
      end

      desc 'Pieces left in the void. isolated: groups or components (walls, columns, beams...) that ' \
           'touch no other volume and have nothing above them. floating: their chain of touching ' \
           'pieces never reaches the ground (height_above_ground says how far up the chain starts). ' \
           'below_ground: they go under the ground level (depth says how far). Checks the pieces of ' \
           'proposal, or the given ids, or else every visible group and component at the top of the ' \
           'active context, against the visible pieces there. ground: the ground level, z = 0 by ' \
           'default. Contacts use bounding boxes, so a piece in the corner of an L-shaped group counts ' \
           'as touching it. Trees, people and furniture standing alone show up as isolated. ' \
           'Changes nothing.'
      param :ids, :entity_ids, kind: :container, optional: true
      param :proposal, :string, optional: true
      param :ground, :length, default: 0
      param :tolerance, :length, default: '1mm'
      param :within_id, :entity_id, kind: :container, optional: true
      def check_orphans(ids:, proposal:, ground:, tolerance:, within_id:)
        invalid!('pass ids or proposal, not both') if ids && proposal
        space.pin(within_id) if within_id
        context = active_pieces.select(&:shown)
        candidates = orphan_candidates(ids, proposal, context)
        nodes = (context + candidates).uniq { |node| node_key(node) }
        index_of = nodes.each_with_index.to_h { |node, i| [node_key(node), i] }
        links = contact_links(nodes, tolerance)
        lowest = cluster_lowest(nodes, links)

        report = { checked: candidates.size, ground: units.length(ground), isolated: [], floating: [], below_ground: [] }
        candidates.each do |candidate|
          index = index_of.fetch(node_key(candidate))
          info = piece_info(candidate.entity).merge(bounds: serializer.bounds(candidate.box))
          report[:isolated] << info if links[index].empty? && !covered?(candidate, nodes, tolerance)
          if lowest[index] > ground + tolerance
            report[:floating] << info.merge(height_above_ground: units.length(lowest[index] - ground))
          end
          if candidate.box.min.z < ground - tolerance
            report[:below_ground] << info.merge(depth: units.length(ground - candidate.box.min.z))
          end
        end
        report
      end

      private

      # The same piece reached twice (from the active context and from the
      # proposal) counts once.
      def node_key(node)
        [node.entity, node.world.to_a.map { |value| value.round(6) }]
      end

      def orphan_candidates(ids, proposal, context)
        return ids.map { |entity| piece_of(entity) } if ids
        return context unless proposal

        pieces = all_pieces.select { |piece| Support::Proposals.of(piece.entity) == proposal }
        not_found!('proposal', proposal) if pieces.empty?
        pieces
      end

      # For each node, the indexes of the nodes it touches or overlaps.
      def contact_links(nodes, tolerance)
        ancestors = nodes.map { |node| ancestor_definitions(node.entity) }
        links = Array.new(nodes.size) { [] }
        (0...nodes.size).to_a.combination(2) do |i, j|
          next if nodes[i].entity == nodes[j].entity || nested?(nodes[i].entity, nodes[j].entity, ancestors[i])
          next unless overlap_of(nodes[i].box, nodes[j].box, tolerance)

          links[i] << j
          links[j] << i
        end
        links
      end

      # The lowest point of the chain of touching pieces each node belongs to.
      def cluster_lowest(nodes, links)
        lowest = Array.new(nodes.size)
        nodes.each_index do |start|
          next if lowest[start]

          cluster = [start]
          member = { start => true }
          cluster.each do |i|
            links[i].each do |j|
              next if member[j]

              member[j] = true
              cluster << j
            end
          end
          bottom = cluster.map { |i| nodes[i].box.min.z }.min
          cluster.each { |i| lowest[i] = bottom }
        end
        lowest
      end

      # Something above it with a footprint over its own (a roof, a canopy).
      def covered?(piece, nodes, tolerance)
        nodes.any? do |other|
          next false if other.entity == piece.entity || other.box.min.z < piece.box.max.z - tolerance

          (0..1).all? do |axis|
            [piece.box.max[axis], other.box.max[axis]].min - [piece.box.min[axis], other.box.min[axis]].max > tolerance
          end
        end
      end
    end
  end
end
