# frozen_string_literal: true

require_relative 'units'
require_relative 'space'
require_relative 'proposals'

module AgentBridge
  module Support
    # Turns SketchUp objects into plain hashes for JSON responses. Lengths go
    # through Units, so they come out in the protocol unit.
    #
    # Positions, vectors and bounds are in model (world) coordinates, also for
    # entities inside groups and components. When that is ambiguous (the
    # entity sits in a component with several copies) they stay in the
    # component's own axes and the result says coordinates: "local".
    class Serializer
      TYPE_NAMES = %w[
        face edge group component_instance construction_line construction_point
        dimension text section_plane image
      ].freeze

      def self.type_name(entity)
        case entity
        when Sketchup::Face then 'face'
        when Sketchup::Edge then 'edge'
        when Sketchup::Group then 'group'
        when Sketchup::ComponentInstance then 'component_instance'
        when Sketchup::ConstructionLine then 'construction_line'
        when Sketchup::ConstructionPoint then 'construction_point'
        when Sketchup::Dimension then 'dimension'
        when Sketchup::Text then 'text'
        when Sketchup::SectionPlane then 'section_plane'
        when Sketchup::Image then 'image'
        else entity.class.name.split('::').last.gsub(/([a-z])([A-Z])/, '\1_\2').downcase
        end
      end

      # @param space [#call, nil] returns the request's Space (lazily, so
      #   commands that need no model never look one up); nil keeps every
      #   value in its own context's coordinates
      def initialize(units, space = nil)
        @units = units
        @space = space
      end

      # Compact description used in lists and command results.
      def summary(entity)
        placement = world_placement(entity)
        data = { id: entity.persistent_id, type: self.class.type_name(entity) }
        if entity.is_a?(Sketchup::Drawingelement)
          data[:tag] = entity.layer && entity.layer.name
          data[:material] = entity.material && entity.material.name
          data[:bounds] = bounds(Space.transform_bounds(entity.bounds, placement || identity))
        end
        data.merge!(local_marker(entity)) unless placement
        data.merge(type_fields(entity, placement || identity))
      end

      # Summary plus geometry details (vertices, transformation...).
      def detail(entity)
        data = summary(entity)
        placement = world_placement(entity) || identity
        case entity
        when Sketchup::Face then data.merge(face_details(entity, placement))
        when Sketchup::Edge then data.merge(edge_details(entity))
        when Sketchup::Group, Sketchup::ComponentInstance then data.merge(container_details(entity, placement))
        else data
        end
      end

      def bounds(box)
        return nil if box.empty?

        { min: @units.point(box.min), max: @units.point(box.max) }
      end

      def camera(camera)
        {
          eye: @units.point(camera.eye),
          target: @units.point(camera.target),
          up: vector(camera.up),
          perspective: camera.perspective?,
          fov: camera.perspective? ? camera.fov.round(Units::PRECISION) : nil,
          height: camera.perspective? ? nil : @units.length(camera.height)
        }
      end

      def color(color)
        format('#%02x%02x%02x', color.red, color.green, color.blue)
      end

      def vector(vector)
        [vector.x, vector.y, vector.z].map { |value| value.to_f.round(Units::PRECISION) + 0.0 }
      end

      private

      # Local -> world for the entity's context; nil when ambiguous.
      def world_placement(entity)
        return identity unless @space && entity.respond_to?(:parent)

        @space.call.to_world(entity.parent)
      end

      def identity
        Geom::Transformation.new
      end

      def local_marker(entity)
        { coordinates: 'local', local_to: entity.parent.name }
      end

      def type_fields(entity, placement)
        case entity
        when Sketchup::Face
          { area: @units.area(entity.area(placement)), normal: vector(world_normal(entity, placement)),
            vertex_count: entity.vertices.size }
        when Sketchup::Edge
          from = entity.start.position.transform(placement)
          to = entity.end.position.transform(placement)
          { start: @units.point(from), end: @units.point(to), length: @units.length(from.distance(to)) }
        when Sketchup::Group, Sketchup::ComponentInstance
          proposal = Proposals.of(entity)
          { name: entity.name, definition: entity.definition.name,
            origin: @units.point((placement * entity.transformation).origin) }.merge(proposal ? { proposal: proposal } : {})
        else
          {}
        end
      end

      # Normals transform with the inverse transpose, so they stay
      # perpendicular to the face even under non-uniform scaling.
      def world_normal(face, placement)
        m = placement.inverse.to_a
        n = face.normal
        Geom::Vector3d.new(
          m[0] * n.x + m[1] * n.y + m[2] * n.z,
          m[4] * n.x + m[5] * n.y + m[6] * n.z,
          m[8] * n.x + m[9] * n.y + m[10] * n.z
        ).normalize
      end

      def face_details(face, placement)
        {
          vertices: loop_points(face.outer_loop, placement),
          holes: face.loops.reject(&:outer?).map { |loop| loop_points(loop, placement) },
          edge_ids: face.edges.map(&:persistent_id),
          back_material: face.back_material && face.back_material.name,
          slope: slope(world_normal(face, placement))
        }
      end

      # Degrees between the face and the horizontal plane: 0 for floors and
      # flat roofs, 90 for walls.
      def slope(normal)
        (Math.acos(normal.z.abs.clamp(0.0, 1.0)) * 180.0 / Math::PI).round(2)
      end

      def edge_details(edge)
        { face_ids: edge.faces.map(&:persistent_id), soft: edge.soft?, smooth: edge.smooth? }
      end

      def container_details(container, placement)
        transformation = placement * container.transformation
        {
          axes: { x: vector(transformation.xaxis), y: vector(transformation.yaxis), z: vector(transformation.zaxis) },
          scale: scale_factors(transformation),
          child_count: container.definition.entities.size,
          instance_count: container.definition.instances.size,
          solid: container.manifold?
        }
      end

      def loop_points(loop, placement)
        loop.vertices.map { |vertex| @units.point(vertex.position.transform(placement)) }
      end

      # Length of each axis column of the 4x4 matrix.
      def scale_factors(transformation)
        matrix = transformation.to_a
        [0, 4, 8].map do |offset|
          Math.sqrt(matrix[offset]**2 + matrix[offset + 1]**2 + matrix[offset + 2]**2).round(Units::PRECISION)
        end
      end
    end
  end
end
