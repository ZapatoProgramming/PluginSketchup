# frozen_string_literal: true

require_relative 'test_helper'

class TestParams < Minitest::Test
  Dispatch = AgentBridge::Dispatch
  Params = AgentBridge::Dispatch::Params
  InvalidParams = AgentBridge::Protocol::InvalidParams

  # A test-only type that doubles numbers and rejects negatives.
  Params.define_type(:test_double) do |value, _spec, _context|
    raise Params::Invalid, 'must not be negative' if value.negative?

    value * 2
  end

  def spec(name, type, required: true, default: Params::NONE, **options)
    Dispatch::ParamSpec.new(name, type, required, default, options)
  end

  def coerce(specs, raw)
    Params.coerce(specs, raw, nil)
  end

  def test_string_is_accepted
    assert_equal({ name: 'wall' }, coerce([spec(:name, :string)], 'name' => 'wall'))
  end

  def test_integer_rejects_floats_and_strings
    [1.5, '1'].each do |bad|
      error = assert_raises(InvalidParams) { coerce([spec(:n, :integer)], 'n' => bad) }
      assert_equal 'n', error.data[:param]
    end
  end

  def test_integer_respects_min_and_max
    specs = [spec(:n, :integer, min: 3, max: 5)]

    assert_raises(InvalidParams) { coerce(specs, 'n' => 2) }
    assert_raises(InvalidParams) { coerce(specs, 'n' => 6) }
    assert_equal({ n: 4 }, coerce(specs, 'n' => 4))
  end

  def test_number_rejects_booleans
    assert_raises(InvalidParams) { coerce([spec(:x, :number)], 'x' => true) }
    assert_equal({ x: 2.0 }, coerce([spec(:x, :number)], 'x' => 2))
  end

  def test_boolean
    assert_equal({ flag: false }, coerce([spec(:flag, :boolean)], 'flag' => false))
    assert_raises(InvalidParams) { coerce([spec(:flag, :boolean)], 'flag' => 'yes') }
  end

  def test_enum_rejects_unknown_value
    specs = [spec(:view, :enum, values: %w[top front])]

    assert_equal({ view: 'top' }, coerce(specs, 'view' => 'top'))
    assert_raises(InvalidParams) { coerce(specs, 'view' => 'iso') }
  end

  def test_unknown_param_is_rejected
    error = assert_raises(InvalidParams) { coerce([spec(:color, :string)], 'colour' => 'red') }

    assert_equal ['colour'], error.data[:unknown]
  end

  def test_missing_required_param
    error = assert_raises(InvalidParams) { coerce([spec(:name, :string)], {}) }

    assert_equal 'name', error.data[:param]
    assert_equal 'is required', error.data[:reason]
  end

  def test_null_counts_as_missing
    assert_raises(InvalidParams) { coerce([spec(:name, :string)], 'name' => nil) }
  end

  def test_optional_absent_is_nil
    assert_equal({ name: nil }, coerce([spec(:name, :string, required: false)], {}))
  end

  def test_default_goes_through_the_converter
    specs = [spec(:x, :test_double, required: false, default: 4)]

    assert_equal({ x: 8 }, coerce(specs, {}))
    assert_equal({ x: 2 }, coerce(specs, 'x' => 1))
  end

  def test_converter_invalid_becomes_invalid_params
    error = assert_raises(InvalidParams) { coerce([spec(:x, :test_double)], 'x' => -1) }

    assert_equal 'x', error.data[:param]
    assert_equal 'must not be negative', error.data[:reason]
  end

  def test_params_must_be_a_hash
    assert_raises(InvalidParams) { coerce([], [1, 2]) }
  end

  def test_schema_lists_options
    schema = spec(:view, :enum, required: false, default: 'top', values: %w[top front]).to_schema

    assert_equal({ name: 'view', type: 'enum', required: false, default: 'top', values: %w[top front] }, schema)
  end

  def test_nullable_accepts_explicit_null
    specs = [spec(:material, :string, nullable: true)]

    assert_equal({ material: nil }, coerce(specs, 'material' => nil))
    assert_equal({ material: 'Brick' }, coerce(specs, 'material' => 'Brick'))
  end

  def test_nullable_still_requires_the_key
    error = assert_raises(InvalidParams) { coerce([spec(:material, :string, nullable: true)], {}) }
    assert_equal 'material', error.data[:param]
  end

  def test_strings
    specs = [spec(:names, :strings)]

    assert_equal({ names: %w[Muros Losas] }, coerce(specs, 'names' => %w[Muros Losas]))
    assert_raises(InvalidParams) { coerce(specs, 'names' => ['Muros', 3]) }
    assert_raises(InvalidParams) { coerce(specs, 'names' => []) }
  end
end
