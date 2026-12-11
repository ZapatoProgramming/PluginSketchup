# frozen_string_literal: true

module AgentBridge
  module Commands
    # Builds a closed volume inside a new group of the active context: one
    # call instead of face + push_pull + group, and nothing merges with the
    # geometry around it. Shared by create_extrusion, create_slab and
    # push_pull(as_group: true).
    module Extruding
      SLOPE_EPSILON = 1e-6

      private

      # @param outline [Array<Geom::Point3d>] in active-context coordinates
      # @param holes [Array<Array<Geom::Point3d>>] inner loops to leave open
      # @param normal [Geom::Vector3d] side the face looks to; a positive
      #   distance extrudes that way
      # @return [Sketchup::Group]
      def extruded_group(outline, holes, normal, distance)
        group = active_entities.add_group
        entities = group.entities
        face = new_face!(entities, outline)
        holes.each { |hole| cut_hole(entities, hole) }
        face.reverse! if face.normal.dot(normal) < 0
        face.pushpull(distance)
        group
      end

      def new_face!(entities, points)
        face = entities.add_face(points)
        fail!('the points do not form a valid face (collinear, repeated or not planar?)') unless face
        face
      rescue ArgumentError => e
        fail!("the points do not form a valid face: #{e.message}")
      end

      # A face drawn inside another one on its plane splits it; erasing the
      # inner part leaves a hole.
      def cut_hole(entities, points)
        inner = entities.add_face(points)
        inner.erase! if inner && inner.valid?
      rescue ArgumentError => e
        fail!("a hole does not form a valid face: #{e.message}")
      end

      # Normal given by the point order (right-hand rule), Newell's method.
      def winding_normal(points)
        x = y = z = 0.0
        points.each_with_index do |point, index|
          following = points[(index + 1) % points.size]
          x += (point.y - following.y) * (point.z + following.z)
          y += (point.z - following.z) * (point.x + following.x)
          z += (point.x - following.x) * (point.y + following.y)
        end
        normal = Geom::Vector3d.new(x, y, z)
        fail!('the points do not span a plane (are they collinear?)') unless normal.valid?

        normal.normalize
      end

      # Faces that are not vertical look up; vertical ones keep the side
      # given by the point order.
      def upward(normal)
        normal.z < -SLOPE_EPSILON ? normal.reverse : normal
      end

      def vertical?(normal)
        normal.z.abs <= SLOPE_EPSILON
      end

      # Degrees between a plane with this normal and the horizontal.
      def slope_degrees(normal)
        (Math.acos(normal.normalize.z.abs.clamp(0.0, 1.0)) * 180.0 / Math::PI).round(2)
      end
    end
  end
end
