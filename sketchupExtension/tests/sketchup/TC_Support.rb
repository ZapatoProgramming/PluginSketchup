# frozen_string_literal: true

require_relative 'test_helper'

class TC_Support < TestUp::TestCase
  include AgentBridgeTestHelper

  Protocol = AgentBridge::Protocol

  def setup
    reset_model
    @context = AgentBridge::Support::Context.new(
      units: AgentBridge::Support::Units.new('m'), registry: AgentBridge::App.registry
    )
  end

  def test_lookup_finds_a_face_by_persistent_id
    face = rectangle

    assert_equal face['id'], @context.lookup.find(face['id'], kind: :face).persistent_id
  end

  def test_deleted_entity_is_not_found
    face = rectangle
    entity(face['id']).erase!

    error = assert_raises(Protocol::EntityNotFound) { call('get_entity', id: face['id']) }
    assert_equal [face['id']], error.data[:ids]
  end

  def test_wrong_kind_is_invalid_params
    rectangle

    assert_raises(Protocol::InvalidParams) { call('push_pull', face_id: rectangle_edge_id, distance: 1) }
  end

  def test_summary_of_one_square_meter_face
    assert_in_delta 1.0, rectangle['area'], 1e-6
  end

  def test_length_accepts_text_with_units
    spec = AgentBridge::Dispatch::ParamSpec.new(:l, :length, true, AgentBridge::Dispatch::Params::NONE, {})

    value = AgentBridge::Dispatch::Params.coerce([spec], { 'l' => '250mm' }, @context)[:l]
    assert_in_delta 9.84252, value, 1e-5
  end

  def test_point_accepts_mixed_numbers_and_text
    spec = AgentBridge::Dispatch::ParamSpec.new(:p, :point, true, AgentBridge::Dispatch::Params::NONE, {})

    point = AgentBridge::Dispatch::Params.coerce([spec], { 'p' => ['1m', 0, 0] }, @context)[:p]
    assert_in_delta 39.3700787, point.x.to_f, 1e-6
  end

  private

  def rectangle_edge_id
    Sketchup.active_model.entities.grep(Sketchup::Edge).first.persistent_id
  end
end
