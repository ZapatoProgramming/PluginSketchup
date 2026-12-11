# frozen_string_literal: true

module AgentBridge
  module Support
    # The only place that converts between the protocol length unit and
    # SketchUp's internal inches.
    class Units
      INCHES_PER_UNIT = {
        'mm' => 1 / 25.4,
        'cm' => 1 / 2.54,
        'm' => 1 / 0.0254,
        'in' => 1.0,
        'ft' => 12.0
      }.freeze

      UNIT_ALIASES = { 'mm' => 'mm', 'cm' => 'cm', 'm' => 'm', 'in' => 'in', '"' => 'in', 'ft' => 'ft', "'" => 'ft' }.freeze

      # "<number><unit>" with an optional unit; accepts "," as decimal mark.
      LENGTH_PATTERN = /\A\s*([-+]?\d*[.,]?\d+)\s*(mm|cm|m|in|ft|"|')?\s*\z/.freeze

      PRECISION = 6

      def self.names
        INCHES_PER_UNIT.keys
      end

      attr_reader :unit

      def initialize(unit)
        raise ArgumentError, "unknown unit: #{unit.inspect}" unless INCHES_PER_UNIT.key?(unit)

        @unit = unit
        @factor = INCHES_PER_UNIT.fetch(unit)
      end

      # Protocol units -> inches.
      def to_inches(value)
        value.to_f * @factor
      end

      # Text such as "250mm", "2,5m", "10'" or "3" (protocol units) -> inches.
      # @return [Float, nil] nil when the text is not in that simple form
      def parse(text)
        match = LENGTH_PATTERN.match(text)
        return nil unless match

        number = match[1].tr(',', '.').to_f
        unit = match[2] ? UNIT_ALIASES.fetch(match[2]) : @unit
        number * INCHES_PER_UNIT.fetch(unit)
      end

      # Inches -> protocol units.
      def length(inches)
        round(inches.to_f / @factor)
      end

      # Square inches -> protocol units squared.
      def area(square_inches)
        round(square_inches.to_f / (@factor**2))
      end

      # Cubic inches -> protocol units cubed.
      def volume(cubic_inches)
        round(cubic_inches.to_f / (@factor**3))
      end

      # Anything with x/y/z in inches -> [x, y, z] in protocol units.
      def point(point)
        [length(point.x), length(point.y), length(point.z)]
      end

      private

      def round(value)
        rounded = value.round(PRECISION)
        rounded.zero? ? 0.0 : rounded
      end
    end
  end
end
