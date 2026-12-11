# frozen_string_literal: true

require_relative 'base'
require_relative 'extruding'

module AgentBridge
  module Commands
    # Basic geometry, drawn in the active context.
    #
    # Points and vectors are model (world) coordinates; when the user has a
    # group open for editing they are converted into its axes.
    #
    # SketchUp flips faces drawn at z=0 so they look down. Every command that
    # creates a face orients it so its normal matches `normal`; a positive
    # push_pull then goes where the caller expects.
    class Drawing < Base
      include Extruding

      UP = [0, 0, 1].freeze
      X_DIRECTION = [1, 0, 0].freeze

      desc 'Draw connected edges through the given points (a polyline).'
      mutates
      param :points, :points, min: 2
      def create_line(points:)
        edges = active_entities.add_edges(active_points(points))
        fail!('the points produce no edges (are they all the same?)') if edges.nil? || edges.empty?

        { edges: serialize_all(edges) }
      end

      desc 'Create a planar face from 3 or more points, in order around the boundary.'
      mutates
      param :points, :points, min: 3
      def create_face(points:)
        face_result(add_face!(active_entities, active_points(points)))
      end

      desc 'Draw a rectangle face. origin is a corner; width runs along the plane x axis and height ' \
           'along its y axis (on the ground: x and y). The face normal matches normal.'
      mutates
      param :origin, :point
      param :width, :length, positive: true
      param :height, :length, positive: true
      param :normal, :vector, default: UP
      def create_rectangle(origin:, width:, height:, normal:)
        origin = active_point(origin)
        normal = active_vector(normal)
        face_result(add_face!(active_entities, rectangle_corners(origin, width, height, normal), normal))
      end

      desc 'Draw a circle as a polygon of `segments` edges, filled with a face unless fill is false.'
      mutates
      param :center, :point
      param :radius, :length, positive: true
      param :normal, :vector, default: UP
      param :segments, :integer, default: 24, min: 3, max: 999
      param :fill, :boolean, default: true
      def create_circle(center:, radius:, normal:, segments:, fill:)
        normal = active_vector(normal)
        closed_shape(active_entities.add_circle(active_point(center), normal, radius, segments), normal, fill)
      end

      desc 'Draw an arc (edges only). Angles in degrees, measured from x_axis around normal.'
      mutates
      param :center, :point
      param :radius, :length, positive: true
      param :start_angle, :angle
      param :end_angle, :angle
      param :normal, :vector, default: UP
      param :x_axis, :vector, default: X_DIRECTION
      param :segments, :integer, default: 12, min: 1, max: 999
      def create_arc(center:, radius:, start_angle:, end_angle:, normal:, x_axis:, segments:)
        invalid!('x_axis must be perpendicular to normal') unless x_axis.perpendicular?(normal)
        invalid!('start_angle and end_angle must differ') if start_angle == end_angle

        center = active_point(center)
        x_axis = active_vector(x_axis)
        normal = active_vector(normal)
        edges = active_entities.add_arc(center, x_axis, normal, radius, start_angle, end_angle, segments)
        { edges: serialize_all(edges) }
      end

      desc 'Draw a regular polygon inscribed in a circle of the given radius, filled unless fill is false.'
      mutates
      param :center, :point
      param :radius, :length, positive: true
      param :sides, :integer, min: 3, max: 999
      param :normal, :vector, default: UP
      param :fill, :boolean, default: true
      def create_polygon(center:, radius:, sides:, normal:, fill:)
        normal = active_vector(normal)
        closed_shape(active_entities.add_ngon(active_point(center), normal, radius, sides), normal, fill)
      end

      desc 'Create a box: a width (x) by depth (y) rectangle at origin, extruded up by height. ' \
           'By default it is wrapped in a group whose origin is the box corner.'
      mutates
      param :origin, :point
      param :width, :length, positive: true
      param :depth, :length, positive: true
      param :height, :length, positive: true
      param :as_group, :boolean, default: true
      proposal_param
      def create_box(origin:, width:, depth:, height:, as_group:, proposal:)
        proposal_needs_group!(proposal, as_group)
        origin = active_point(origin)
        return loose_box(origin, width, depth, height) unless as_group

        group = active_entities.add_group
        extrude_box(group.entities, ORIGIN, width, depth, height)
        group.transform!(Geom::Transformation.new(origin))
        { group: serialize(mark_proposal(group, proposal)) }
      end

      desc 'Extrude a flat outline into a new group in one call (no loose face is left behind). ' \
           'points: 3 or more, in order around the outline, all on one plane. The face looks up, or ' \
           'for a vertical outline to the side given by the point order (counter-clockwise seen from ' \
           'that side), unless normal says otherwise; a positive distance extrudes that way.'
      mutates
      param :points, :points, min: 3
      param :distance, :length, nonzero: true
      param :normal, :vector, optional: true
      param :name, :string, optional: true
      proposal_param
      def create_extrusion(points:, distance:, normal:, name:, proposal:)
        outline = active_points(points)
        facing = normal ? active_vector(normal) : upward(winding_normal(outline))
        group = extruded_group(outline, [], facing, distance)
        group.name = name if name
        { group: serialize(mark_proposal(group, proposal)) }
      end

      desc 'Create a slab as a new group: points (3 or more, in order, on one plane, which may be ' \
           'sloped) are its top surface, and the slab hangs below it with thickness measured ' \
           'perpendicular to that surface. For floors, flat or sloped roofs and ramps. Returns the ' \
           'slope in degrees.'
      mutates
      param :points, :points, min: 3
      param :thickness, :length, positive: true
      param :name, :string, optional: true
      proposal_param
      def create_slab(points:, thickness:, name:, proposal:)
        outline = active_points(points)
        up = upward(winding_normal(outline))
        invalid!('the surface is vertical; use create_extrusion for walls') if vertical?(up)

        group = extruded_group(outline, [], up, -thickness)
        group.name = name if name
        { group: serialize(mark_proposal(group, proposal)), slope: slope_degrees(up) }
      end

      private

      def loose_box(origin, width, depth, height)
        created = track_new_entities(active_entities) do
          extrude_box(active_entities, origin, width, depth, height)
        end
        { faces: serialize_all(created.grep(Sketchup::Face)) }
      end

      def extrude_box(entities, origin, width, depth, height)
        base = add_face!(entities, rectangle_corners(origin, width, depth, Z_AXIS), Z_AXIS)
        base.pushpull(height)
      end

      def rectangle_corners(origin, width, height, normal)
        x_axis, y_axis = normal.axes
        across = scaled(x_axis, width)
        up = scaled(y_axis, height)
        [origin, origin + across, origin + across + up, origin + up]
      end

      def scaled(vector, length)
        result = vector.clone
        result.length = length
        result
      end

      def closed_shape(edges, normal, fill)
        return { face: nil, edges: serialize_all(edges) } unless fill

        face_result(add_face!(active_entities, edges, normal))
      end

      # @param boundary [Array<Geom::Point3d>, Array<Sketchup::Edge>]
      def add_face!(entities, boundary, normal = nil)
        face = entities.add_face(boundary)
        fail!('the points do not form a valid face (collinear, repeated or not planar?)') unless face
        face.reverse! if normal && face.normal.dot(normal) < 0
        face
      rescue ArgumentError => e
        fail!("the points do not form a valid face: #{e.message}")
      end

      def face_result(face)
        { face: serialize(face), edges: serialize_all(face.edges) }
      end
    end
  end
end
