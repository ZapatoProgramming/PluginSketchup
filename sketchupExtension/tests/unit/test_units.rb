# frozen_string_literal: true

require_relative 'test_helper'

class TestUnits < Minitest::Test
  Units = AgentBridge::Support::Units
  Point = Struct.new(:x, :y, :z)

  def test_meters_to_inches
    assert_in_delta 39.370079, Units.new('m').to_inches(1), 1e-6
  end

  def test_inches_to_protocol_length
    assert_equal 1.0, Units.new('m').length(39.3700787)
    assert_equal 25.4, Units.new('mm').length(1)
  end

  def test_area_uses_squared_factor
    assert_equal 645.16, Units.new('mm').area(1.0)
  end

  def test_point_converts_each_coordinate
    assert_equal [1.0, 0.0, 2.0], Units.new('m').point(Point.new(39.3700787, 0, 78.7401574))
  end

  def test_negative_zero_is_normalised
    assert_equal '0.0', Units.new('m').length(-0.0000001).to_s
  end

  def test_unknown_unit_is_rejected
    assert_raises(ArgumentError) { Units.new('yd') }
  end

  def test_parse_with_explicit_units
    units = Units.new('m')

    assert_in_delta 9.84252, units.parse('250mm'), 1e-5
    assert_in_delta 98.425197, units.parse('2,5m'), 1e-5
    assert_in_delta 9.84252, units.parse(' 25 cm '), 1e-5
    assert_in_delta 120.0, units.parse("10'"), 1e-9
    assert_in_delta 6.0, units.parse('6"'), 1e-9
    assert_in_delta(-19.685039, units.parse('-0.5m'), 1e-5)
  end

  def test_parse_without_units_uses_protocol_unit
    assert_in_delta 118.110236, Units.new('m').parse('3'), 1e-5
    assert_in_delta 0.118110, Units.new('mm').parse('3'), 1e-5
  end

  def test_parse_returns_nil_for_unknown_text
    assert_nil Units.new('m').parse('three meters')
    assert_nil Units.new('m').parse("5'6\"")
  end
end
