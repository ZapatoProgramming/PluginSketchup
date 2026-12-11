# frozen_string_literal: true

require_relative '../dispatch/params'

module AgentBridge
  module Support
    # Parameter types that need SketchUp: lengths, angles, points, vectors,
    # colors and entity references. Registered with Dispatch::Params.
    #
    #   :length       number (protocol units) or text with units ("250mm")
    #                 options: positive: true, nonzero: true
    #   :angle        degrees -> radians
    #   :point        [x, y, z] of lengths -> Geom::Point3d
    #   :points       list of points; option min: (default 1)
    #   :displacement [x, y, z] of lengths -> Geom::Vector3d (may be zero)
    #   :vector       [x, y, z] unitless, non-zero -> Geom::Vector3d (direction)
    #   :scale        number or [sx, sy, sz], all > 0 -> [sx, sy, sz]
    #   :color        "#RRGGBB", [r, g, b] or a color name -> Sketchup::Color
    #   :entity_id    persistent id -> entity; option kind:
    #   :entity_ids   list of persistent ids -> entities; options kind:, min: (default 1)
    module Types
      Invalid = Dispatch::Params::Invalid

      module_function

      def length(value, units)
        inches = case value
                 when Numeric then units.to_inches(value)
                 when String then units.parse(value) || parse_with_sketchup(value)
                 else raise Invalid, 'must be a number or a text with units such as "250mm"'
                 end
        raise Invalid, 'must be a finite number' unless inches.finite?

        inches
      end

      # Fallback for forms such as 5'6" that SketchUp itself understands.
      def parse_with_sketchup(text)
        text.to_l.to_f
      rescue ArgumentError
        raise Invalid, "unrecognized length #{text.inspect}"
      end

      def check_sign!(inches, spec)
        raise Invalid, 'must be greater than zero' if spec.options[:positive] && inches <= 0
        raise Invalid, 'must not be zero' if spec.options[:nonzero] && inches.zero?

        inches
      end

      def triple(value, what)
        raise Invalid, "must be #{what} as [x, y, z]" unless value.is_a?(Array) && value.size == 3

        value
      end

      def point(value, units)
        Geom::Point3d.new(*triple(value, 'a point').map { |coordinate| length(coordinate, units) })
      end

      def numbers(value, what)
        triple(value, what).each do |number|
          raise Invalid, "must be #{what} of numbers" unless number.is_a?(Numeric)
        end
      end

      def entity_ids(value, spec)
        min = spec.options.fetch(:min, 1)
        raise Invalid, 'must be a list of entity ids' unless value.is_a?(Array) && value.all? { |id| id.is_a?(Integer) }
        raise Invalid, "needs at least #{min} id(s)" if value.size < min
        raise Invalid, 'contains repeated ids' if value.uniq.size != value.size

        value
      end

      def color(value)
        case value
        when /\A#\h{6}\z/ then Sketchup::Color.new(*value[1..-1].scan(/../).map(&:hex))
        when String then Sketchup::Color.new(value)
        when Array then rgb(value)
        else raise Invalid, 'must be "#RRGGBB", [r, g, b] or a color name'
        end
      rescue ArgumentError
        raise Invalid, "unknown color #{value.inspect}"
      end

      def rgb(value)
        valid = value.size.between?(3, 4) && value.all? { |c| c.is_a?(Integer) && c.between?(0, 255) }
        raise Invalid, 'must be [r, g, b] with values 0-255' unless valid

        Sketchup::Color.new(*value)
      end

      Dispatch::Params.define_type(:length) do |value, spec, context|
        Types.check_sign!(Types.length(value, context.units), spec)
      end

      Dispatch::Params.define_type(:angle) do |value|
        raise Invalid, 'must be a number of degrees' unless value.is_a?(Numeric)

        value.to_f * Math::PI / 180.0
      end

      Dispatch::Params.define_type(:point) do |value, _spec, context|
        Types.point(value, context.units)
      end

      Dispatch::Params.define_type(:points) do |value, spec, context|
        min = spec.options.fetch(:min, 1)
        raise Invalid, 'must be a list of points' unless value.is_a?(Array)
        raise Invalid, "needs at least #{min} points" if value.size < min

        value.each_with_index.map do |point, index|
          begin
            Types.point(point, context.units)
          rescue Invalid => e
            raise Invalid, "point #{index} #{e.message}"
          end
        end
      end

      Dispatch::Params.define_type(:displacement) do |value, _spec, context|
        Geom::Vector3d.new(*Types.triple(value, 'a displacement').map { |c| Types.length(c, context.units) })
      end

      Dispatch::Params.define_type(:vector) do |value|
        vector = Geom::Vector3d.new(*Types.numbers(value, 'a vector').map(&:to_f))
        raise Invalid, 'must not be the zero vector' unless vector.valid?

        vector
      end

      Dispatch::Params.define_type(:scale) do |value|
        factors = value.is_a?(Numeric) ? [value] * 3 : Types.numbers(value, 'scale factors')
        raise Invalid, 'factors must be greater than zero' unless factors.all?(&:positive?)

        factors.map(&:to_f)
      end

      Dispatch::Params.define_type(:color) do |value|
        Types.color(value)
      end

      Dispatch::Params.define_type(:entity_id) do |value, spec, context|
        raise Invalid, 'must be an entity id (integer)' unless value.is_a?(Integer)

        context.lookup.find(value, kind: spec.options[:kind])
      end

      Dispatch::Params.define_type(:entity_ids) do |value, spec, context|
        context.lookup.find_all(Types.entity_ids(value, spec), kind: spec.options[:kind])
      end
    end
  end
end
