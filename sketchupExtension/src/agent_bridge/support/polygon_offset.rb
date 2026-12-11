# frozen_string_literal: true

module AgentBridge
  module Support
    # 2D polygon offset (SketchUp has no offset in its Ruby API). Pure math on
    # [x, y] arrays so it can be tested outside SketchUp.
    #
    # Each edge moves `distance` towards the polygon interior and every new
    # vertex is the intersection of its two moved neighbour edges. A
    # positive distance shrinks the polygon whatever its orientation.
    module PolygonOffset
      # The offset collapses, flips or self-intersects the polygon.
      class Degenerate < StandardError; end

      EPSILON = 1e-9

      module_function

      # @param points [Array<Array(Numeric, Numeric)>] closed loop, no repeat of the first point
      # @return [Array<Array(Float, Float)>] same order and count as `points`
      # @raise [Degenerate]
      def offset(points, distance)
        points = points.map { |x, y| [x.to_f, y.to_f] }
        raise Degenerate, 'a polygon needs at least 3 points' if points.size < 3

        area = signed_area(points)
        raise Degenerate, 'the polygon has no area' if area.abs < EPSILON

        counter_clockwise = area.positive?
        loop_ccw = counter_clockwise ? points : points.reverse
        moved = offset_counter_clockwise(loop_ccw, distance)
        result = counter_clockwise ? moved : moved.reverse
        validate!(points, result, area)
        result
      end

      # Shoelace formula: positive for counter-clockwise loops.
      def signed_area(points)
        sum = points.each_with_index.reduce(0.0) do |acc, (point, index)|
          following = points[(index + 1) % points.size]
          acc + (point[0] * following[1]) - (following[0] * point[1])
        end
        sum / 2.0
      end

      # True when two non-adjacent edges touch or cross.
      def self_intersecting?(points)
        edges = edges_of(points)
        count = edges.size
        (0...count).any? do |i|
          ((i + 2)...count).any? do |j|
            next false if i.zero? && j == count - 1 # first and last edges are adjacent

            segments_intersect?(*edges[i], *edges[j])
          end
        end
      end

      # True when any edge of `a` touches or crosses any edge of `b`.
      def polygons_intersect?(first, second)
        edges_of(first).any? do |edge|
          edges_of(second).any? { |other| segments_intersect?(*edge, *other) }
        end
      end

      def offset_counter_clockwise(points, distance)
        count = points.size
        Array.new(count) do |i|
          offset_vertex(points[(i - 1) % count], points[i], points[(i + 1) % count], distance)
        end
      end

      def offset_vertex(previous, current, following, distance)
        incoming = subtract(current, previous)
        outgoing = subtract(following, current)
        inward_in = left_normal(incoming)
        inward_out = left_normal(outgoing)

        start_in = add(previous, scale(inward_in, distance))
        start_out = add(current, scale(inward_out, distance))
        denominator = cross(incoming, outgoing)
        # Parallel neighbours (collinear vertex): just move the point.
        return add(current, scale(inward_in, distance)) if denominator.abs < EPSILON

        t = cross(subtract(start_out, start_in), outgoing) / denominator
        add(start_in, scale(incoming, t))
      end

      def validate!(original, result, original_area)
        new_area = signed_area(result)
        raise Degenerate, 'the offset collapses the polygon' if new_area.abs < EPSILON
        raise Degenerate, 'the offset flips the polygon' if (new_area > 0) != (original_area > 0)
        raise Degenerate, 'the offset turns edges inside out' if reversed_edge?(original, result)
        raise Degenerate, 'the offset self-intersects' if self_intersecting?(result)
      end

      # An edge that now points the other way (or vanished) means the offset
      # went past the point where that part of the polygon collapses. The
      # area sign alone misses it: a square shrunk too far comes back rotated
      # 180 degrees, with its orientation intact.
      def reversed_edge?(original, result)
        edges_of(original).zip(edges_of(result)).any? do |(a, b), (c, d)|
          dot(subtract(b, a), subtract(d, c)) <= EPSILON
        end
      end

      def edges_of(points)
        points.each_index.map { |i| [points[i], points[(i + 1) % points.size]] }
      end

      def segments_intersect?(p1, p2, p3, p4)
        d1 = orientation(p3, p4, p1)
        d2 = orientation(p3, p4, p2)
        d3 = orientation(p1, p2, p3)
        d4 = orientation(p1, p2, p4)
        return true if opposite?(d1, d2) && opposite?(d3, d4)

        touches?(d1, p3, p4, p1) || touches?(d2, p3, p4, p2) ||
          touches?(d3, p1, p2, p3) || touches?(d4, p1, p2, p4)
      end

      def opposite?(first, second)
        (first > EPSILON && second < -EPSILON) || (first < -EPSILON && second > EPSILON)
      end

      # `point` is collinear with segment a-b and lies within it.
      def touches?(orientation_value, a, b, point)
        orientation_value.abs <= EPSILON && within?(a[0], b[0], point[0]) && within?(a[1], b[1], point[1])
      end

      def within?(bound_a, bound_b, value)
        value >= [bound_a, bound_b].min - EPSILON && value <= [bound_a, bound_b].max + EPSILON
      end

      def orientation(a, b, point)
        cross(subtract(b, a), subtract(point, a))
      end

      def left_normal(vector)
        length = Math.hypot(vector[0], vector[1])
        raise Degenerate, 'the polygon has a zero-length edge' if length < EPSILON

        [-vector[1] / length, vector[0] / length]
      end

      def add(a, b)
        [a[0] + b[0], a[1] + b[1]]
      end

      def subtract(a, b)
        [a[0] - b[0], a[1] - b[1]]
      end

      def scale(vector, factor)
        [vector[0] * factor, vector[1] * factor]
      end

      def cross(a, b)
        (a[0] * b[1]) - (a[1] * b[0])
      end

      def dot(a, b)
        (a[0] * b[0]) + (a[1] * b[1])
      end
    end
  end
end
