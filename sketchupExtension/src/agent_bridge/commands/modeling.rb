# frozen_string_literal: true

require_relative 'base'
require_relative 'extruding'
require_relative '../support/polygon_offset'

module AgentBridge
  module Commands
    # Push/Pull, Follow Me and Offset.
    class Modeling < Base
      include Extruding

      desc 'Push/pull a face along its normal. Positive distance extrudes towards the normal, ' \
           'negative pushes against it (pushing through a solid cuts a hole). copy: true keeps ' \
           'the original face, like holding Ctrl. as_group: true leaves the face untouched and ' \
           'extrudes a copy of it (holes included) into a new group of the active context, also ' \
           'for a face inside a group: the way to add volume without merging with what is there.'
      mutates
      param :face_id, :entity_id, kind: :face
      param :distance, :length, nonzero: true
      param :copy, :boolean, default: false
      param :as_group, :boolean, default: false
      param :name, :string, optional: true
      proposal_param
      def push_pull(face_id:, distance:, copy:, as_group:, name:, proposal:)
        proposal_needs_group!(proposal, as_group)
        return push_pull_into_group(face_id, distance, name, proposal) if as_group

        face = face_id
        created = track_new_entities(face.parent.entities) { face.pushpull(distance, copy) }
        { created: serialize_all(created), face: face.valid? ? serialize(face) : nil }
      end

      desc 'Follow Me: extrude a face along a path of connected edges (path_ids, in order). ' \
           'The path usually starts on the face plane.'
      mutates
      param :face_id, :entity_id, kind: :face
      param :path_ids, :entity_ids, kind: :edge
      def follow_me(face_id:, path_ids:)
        succeeded = false
        created = track_new_entities(face_id.parent.entities) { succeeded = face_id.followme(path_ids) }
        fail!('follow me failed; the path must be connected edges that start at the face') unless succeeded

        { created: serialize_all(created) }
      end

      desc 'Offset every loop of a face, like the Offset tool. Positive distance offsets inward ' \
           '(the face shrinks and holes grow), negative outward. The new loops are drawn on the ' \
           'face plane and split it.'
      mutates
      param :face_id, :entity_id, kind: :face
      param :distance, :length, nonzero: true
      def offset_face(face_id:, distance:)
        face = face_id
        plane = plane_transformation(face)
        loops = face.loops.map { |loop| offset_loop(loop, plane, loop.outer? ? distance : -distance) }
        ensure_loops_apart!(loops)

        entities = face.parent.entities
        created = track_new_entities(entities) do
          loops.each { |points| draw_loop(entities, points.map { |x, y| Geom::Point3d.new(x, y, 0).transform(plane) }) }
        end
        { created: serialize_all(created) }
      end

      private

      def push_pull_into_group(face, distance, name, proposal)
        placement = space.to_world(face.parent) || ambiguous!(face.parent)
        to_active = space.active_to_world.inverse * placement
        loop_points = ->(loop) { loop.vertices.map { |vertex| vertex.position.transform(to_active) } }
        holes = face.loops.reject(&:outer?).map(&loop_points)
        normal = face.normal.transform(to_active)
        group = extruded_group(loop_points.call(face.outer_loop), holes, normal, distance)
        group.name = name if name
        { group: serialize(mark_proposal(group, proposal)), face: serialize(face) }
      end

      # Local frame of the face plane: x/y lie on the face, z is its normal.
      def plane_transformation(face)
        x_axis, y_axis, z_axis = face.normal.axes
        Geom::Transformation.axes(face.vertices.first.position, x_axis, y_axis, z_axis)
      end

      def offset_loop(loop, plane, distance)
        to_plane = plane.inverse
        points = loop.vertices.map do |vertex|
          local = vertex.position.transform(to_plane)
          [local.x.to_f, local.y.to_f]
        end
        Support::PolygonOffset.offset(points, distance)
      rescue Support::PolygonOffset::Degenerate => e
        fail!("offset too large for this face: #{e.message}")
      end

      def ensure_loops_apart!(loops)
        loops.combination(2).each do |first, second|
          next unless Support::PolygonOffset.polygons_intersect?(first, second)

          fail!('offset too large for this face: the outline and a hole would cross')
        end
      end

      # add_face, unlike add_edges + find_faces, splits the face the loop lies
      # on. Around a hole it makes a ring and leaves the hole open.
      def draw_loop(entities, points)
        entities.add_face(points)
      end
    end
  end
end
