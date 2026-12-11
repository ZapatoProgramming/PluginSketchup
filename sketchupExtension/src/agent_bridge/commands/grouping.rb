# frozen_string_literal: true

require_relative 'base'
require_relative 'copying'
require_relative '../support/paths'

module AgentBridge
  module Commands
    # Groups, components and explode.
    class Grouping < Base
      include Copying

      desc 'Group entities of the active context into a new group.'
      mutates
      param :ids, :entity_ids, kind: :drawing
      param :name, :string, optional: true
      proposal_param
      def create_group(ids:, name:, proposal:)
        group = group!(ids)
        group.name = name if name
        { group: serialize(mark_proposal(group, proposal)) }
      end

      desc 'Turn entities of the active context into a component instance with a new definition. ' \
           'If the name is taken, SketchUp-style numbering is added. Its insertion point is the min ' \
           'corner of its bounds, as with SketchUp\'s Make Component.'
      mutates
      param :ids, :entity_ids, kind: :drawing
      param :name, :string
      proposal_param
      def create_component(ids:, name:, proposal:)
        instance = group!(ids).to_component
        instance.definition.name = model.definitions.unique_name(name)
        move_origin_to_corner(instance)
        { instance: serialize(mark_proposal(instance, proposal)), definition: instance.definition.name }
      end

      desc 'Place a new instance of an existing component definition. position is where the ' \
           'component\'s insertion point goes (for components made with create_component, the min ' \
           'corner of its bounds), and rotation (degrees) turns it around the vertical axis through ' \
           'that point, not around its center. To turn it about its center, use rotate_entities ' \
           'afterwards with center = the middle of its bounds.'
      mutates
      param :definition, :string
      param :position, :point
      param :rotation, :angle, default: 0
      proposal_param
      def place_component(definition:, position:, rotation:, proposal:)
        { instance: serialize(mark_proposal(place(find_definition!(definition), position, rotation), proposal)) }
      end

      desc 'Load a component from a .skp file on this computer (a tree, a person or furniture ' \
           'downloaded from 3D Warehouse, a library item...) and place it. path is the full path of ' \
           'the .skp on this computer (network paths are refused); a file loaded before is reused. position and rotation work as in ' \
           'place_component; without position the component is only loaded (see list_components). ' \
           'size is its width, depth and height, to check the scale.'
      mutates
      param :path, :string
      param :position, :point, optional: true
      param :rotation, :angle, default: 0
      proposal_param
      def load_component(path:, position:, rotation:, proposal:)
        definition = load_definition!(path)
        instance = position && mark_proposal(place(definition, position, rotation), proposal)
        bounds = definition.bounds
        {
          definition: definition.name,
          size: [bounds.width, bounds.height, bounds.depth].map { |extent| units.length(extent) },
          instance: instance && serialize(instance)
        }
      end

      desc 'Duplicate groups or component instances with a transformation, to reuse what the model ' \
           'already has (a roof, a bay, a wall, a column, a facade module) instead of redrawing it. ' \
           'The sources may sit inside other groups (a wall inside a wing); the copies always land in ' \
           'the active context. Each copy is scaled, mirrored and rotated about center, then moved by ' \
           'vector; several ids move as one block. center defaults to the middle of their combined ' \
           'bounds. Copies keep name, tag and material. A copied group gets its own definition, so ' \
           'editing it leaves the original alone; component copies stay linked to their definition. ' \
           'A mirrored group copy has the mirror built into its geometry and its faces turned the ' \
           'right way (faces_reversed counts them); mirrored_components counts component copies ' \
           'left mirrored. within_id: the copy that holds the sources, when they are inside a ' \
           'component with several copies. tag puts each copy and everything inside it on that tag, ' \
           'so nothing keeps the original\'s tag (a component copy whose contents carry other tags ' \
           'gets its own definition: made_unique counts them). Copies belong to proposal, or to no ' \
           'proposal when it is omitted, never to the original\'s. Model coordinates.'
      mutates
      param :ids, :entity_ids, kind: :container
      param :vector, :displacement, default: [0, 0, 0]
      param :rotation, :angle, default: 0
      param :axis, :vector, default: [0, 0, 1]
      param :center, :point, optional: true
      param :scale, :scale, default: 1
      param :mirror, :enum, values: %w[x y z], optional: true
      param :within_id, :entity_id, kind: :container, optional: true
      param :tag, :string, optional: true
      proposal_param
      def copy_entities(ids:, vector:, rotation:, axis:, center:, scale:, mirror:, within_id:, tag:, proposal:)
        layer = tag && find_tag!(tag)
        space.pin(within_id) if within_id
        pivot = center || combined_center(ids)
        world = Geom::Transformation.translation(vector) *
                Geom::Transformation.rotation(pivot, axis, rotation) *
                Geom::Transformation.scaling(pivot, *mirror_factors(scale, mirror))
        results = ids.map { |source| copy_to_active(source, world * world_transformation(source)) }
        copies = results.map { |result| result[:copy] }
        made_unique = copies.sum { |copy| adopt!(copy, layer, proposal) }
        {
          copies: serialize_all(copies),
          made_unique: made_unique,
          faces_reversed: results.sum { |result| result[:faces_reversed] },
          mirrored_components: copies.count { |copy| copy.is_a?(Sketchup::ComponentInstance) && mirrored?(copy.transformation) }
        }
      end

      desc 'Linear array: add count copies of a group or component instance, each one offset ' \
           'further by offset [dx, dy, dz] (copy n sits at n × offset from the original, which stays). ' \
           'Copies keep the name and material; they keep the tag unless tag is given, which puts ' \
           'each copy and everything inside it on that tag (as in copy_entities). Copies belong to ' \
           'proposal, or to no proposal when it is omitted. offset is in model coordinates.'
      mutates
      param :id, :entity_id, kind: :container
      param :count, :integer, min: 1, max: 1000
      param :offset, :displacement
      param :tag, :string, optional: true
      proposal_param
      def array_copies(id:, count:, offset:, tag:, proposal:)
        layer = tag && find_tag!(tag)
        parent = id.parent
        placement = space.to_world(parent) || ambiguous!(parent)
        step = offset.transform(placement.inverse)
        copies = (1..count).map do |n|
          copy_of(id, Geom::Transformation.translation(Geom::Vector3d.new(step.x * n, step.y * n, step.z * n)))
        end
        made_unique = copies.sum { |copy| adopt!(copy, layer, proposal) }
        { copies: serialize_all(copies), made_unique: made_unique }
      end

      desc 'Explode a group or component instance into its loose entities.'
      mutates
      param :id, :entity_id, kind: :container
      def explode(id:)
        created = Array(id.explode).grep(Sketchup::Drawingelement).select(&:valid?)
        { created: serialize_all(created) }
      end

      desc 'Component definitions in the model (group and image definitions are left out).'
      def list_components
        definitions = model.definitions.reject { |definition| definition.group? || definition.image? }
        { components: definitions.map { |definition| definition_info(definition) } }
      end

      private

      # Moves the definition's origin to the min corner of its geometry,
      # keeping the geometry where it is.
      def move_origin_to_corner(instance)
        definition = instance.definition
        corner = definition.bounds.min
        shift = Geom::Vector3d.new(corner.x, corner.y, corner.z)
        return unless shift.valid? # zero vector: already there

        definition.entities.transform_entities(Geom::Transformation.translation(shift.reverse), definition.entities.to_a)
        instance.transform!(Geom::Transformation.translation(shift))
      end

      # @param shift [Geom::Transformation] in the source's parent coordinates
      def copy_of(source, shift)
        copy = if source.is_a?(Sketchup::Group)
                 group_copy(source).tap { |group| group.transform!(shift) }
               else
                 source.parent.entities.add_instance(source.definition, shift * source.transformation)
               end
        copy.name = source.name
        copy.layer = source.layer
        copy.material = source.material
        copy
      end

      # SketchUp lets group copies share a definition until one is edited;
      # making it unique now keeps later edits (by id) on this copy only.
      def group_copy(group)
        copy = group.copy
        copy.make_unique if copy.definition.instances.size > 1
        copy
      end

      # @param position [Geom::Point3d] model coordinates
      def place(definition, position, rotation)
        placement = Geom::Transformation.new(active_point(position)) *
                    Geom::Transformation.rotation(ORIGIN, Z_AXIS, rotation)
        active_entities.add_instance(definition, placement)
      end

      def load_definition!(path)
        invalid!('path cannot be a network path; copy the file to this computer first', path: path) if Support::Paths.network?(path)

        file = File.expand_path(path)
        invalid!('path must point to a .skp file', path: path) unless File.extname(file).casecmp('.skp').zero?
        not_found!('file', file) unless File.file?(file)

        model.definitions.load(file)
      rescue IOError, ArgumentError => e
        fail!("SketchUp could not load #{file}: #{e.message}", path: file)
      end

      def combined_center(containers)
        box = Geom::BoundingBox.new
        containers.each do |container|
          placement = space.to_world(container.parent) || ambiguous_copy!(container.parent)
          box.add(Support::Space.transform_bounds(container.bounds, placement))
        end
        box.center
      end

      def mirror_factors(factors, axis)
        return factors unless axis

        index = %w[x y z].index(axis)
        factors.each_with_index.map { |factor, i| i == index ? -factor : factor }
      end

      def group!(entities)
        in_active_context!(entities)
        active_entities.add_group(entities)
      end

      def definition_info(definition)
        { name: definition.name, instances: definition.instances.size, bounds: serializer.bounds(definition.bounds) }
      end
    end
  end
end
