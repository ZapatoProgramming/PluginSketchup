# frozen_string_literal: true

require_relative 'copying'

module AgentBridge
  module Commands
    # How groups and component instances meet: bounding boxes in model
    # coordinates, refined with the exact shared volume when SketchUp Pro can
    # measure it. Shared by check_clashes, find_adjacent and check_orphans.
    module Contacts
      include Copying

      # A group or component instance where it sits in the model.
      Piece = Struct.new(:entity, :world, :box, :shown)

      private

      # The groups and components at the top of the active context.
      def active_pieces
        to_world = space.active_to_world
        active_entities.select { |entity| container?(entity) }
                       .map { |entity| piece(entity, to_world * entity.transformation, shown?(entity)) }
      end

      # Every group and component in the model, at any depth.
      def all_pieces
        list = []
        Support::Proposals.each_container(model.entities) { |entity, world, shown| list << piece(entity, world, shown) }
        list
      end

      def piece_of(entity)
        piece(entity, world_transformation(entity), shown?(entity))
      end

      def piece(entity, world, shown)
        Piece.new(entity, world, Support::Space.transform_bounds(entity.definition.bounds, world), shown)
      end

      def shown?(entity)
        !entity.hidden? && (entity.layer.nil? || entity.layer.visible?)
      end

      # Definitions that hold `entity`, directly or through other groups.
      def ancestor_definitions(entity, found = {})
        parent = entity.parent
        return found if parent.is_a?(Sketchup::Model) || found[parent]

        found[parent] = true
        parent.instances.each { |instance| ancestor_definitions(instance, found) }
        found
      end

      # One piece inside the other: their boxes always meet, which says nothing.
      def nested?(first, second, first_ancestors = nil)
        (first_ancestors || ancestor_definitions(first))[second.definition] ||
          ancestor_definitions(second)[first.definition]
      end

      # Shared box of two boxes, in inches; nil when they are farther apart
      # than tolerance. A size up to tolerance means they only meet.
      def overlap_of(first, second, tolerance)
        min = (0..2).map { |axis| [first.min[axis], second.min[axis]].max }
        max = (0..2).map { |axis| [first.max[axis], second.max[axis]].min }
        size = (0..2).map { |axis| max[axis] - min[axis] }
        return nil if size.any? { |extent| extent < -tolerance }

        { min: Geom::Point3d.new(*min), max: Geom::Point3d.new(*max), size: size }
      end

      # @return [Array(Symbol, Hash)] :crossing, :touching or :box_overlap_only,
      #   and for :crossing the shared volume
      def contact_kind(first, second, overlap, tolerance)
        return [:touching, {}] if overlap[:size].min <= tolerance

        inches = exact_volume(first, second)
        return [:crossing, { volume: nil, exact: false }] if inches.nil?
        return [:crossing, { volume: units.volume(inches), exact: true }] if inches > tolerance**3

        [:box_overlap_only, {}]
      end

      # Shared volume of two solids in cubic inches (SketchUp Pro), measured on
      # throwaway copies placed side by side in the active context, inside an
      # operation that is always aborted: the model and its undo history stay
      # as they were. nil when it cannot be measured.
      def exact_volume(first, second)
        return nil unless first.world && second.world
        return nil unless Sketchup.is_pro? && first.entity.manifold? && second.entity.manifold?

        model.start_operation('Agent: measure overlap', true)
        begin
          a = copy_to_active(first.entity, first.world)[:copy]
          b = copy_to_active(second.entity, second.world)[:copy]
          shared = a.intersect(b)
          shared && shared.valid? && shared.manifold? ? shared.volume : 0.0
        ensure
          model.abort_operation
        end
      end

      def piece_info(entity)
        proposal = Support::Proposals.of(entity)
        info = { id: entity.persistent_id, name: label(entity), tag: entity.layer && entity.layer.name }
        proposal ? info.merge(proposal: proposal) : info
      end

      def label(container)
        container.name.empty? ? container.definition.name : container.name
      end
    end
  end
end
