# frozen_string_literal: true

require_relative 'test_helper'

class TC_Solids < TestUp::TestCase
  include AgentBridgeTestHelper

  Protocol = AgentBridge::Protocol

  def setup
    reset_model
    # Two 2 m cubes overlapping in a 1 x 2 x 2 slab.
    @target = box(width: 2, depth: 2, height: 2)
    @tool = box(origin: [1, 0, 0], width: 2, depth: 2, height: 2)
  end

  def pro_only!
    skip('needs SketchUp Pro') unless Sketchup.is_pro?
  end

  def test_union_volume
    pro_only!
    result = call('solid_union', target_id: @target['id'], tool_id: @tool['id'])['result']

    assert_in_delta 12.0, volume_in_cubic_meters(entity(result['id'])), 1e-6
  end

  def test_subtract_is_target_minus_tool
    pro_only!
    result = call('solid_subtract', target_id: @target['id'], tool_id: @tool['id'])['result']

    shape = entity(result['id'])
    assert_in_delta 4.0, volume_in_cubic_meters(shape), 1e-6
    assert_in_delta 0.0, shape.bounds.min.x, 1e-6
  end

  def test_intersect_volume
    pro_only!
    result = call('solid_intersect', target_id: @target['id'], tool_id: @tool['id'])['result']

    assert_in_delta 4.0, volume_in_cubic_meters(entity(result['id'])), 1e-6
  end

  def test_trim_keeps_the_tool
    pro_only!
    call('solid_trim', target_id: @target['id'], tool_id: @tool['id'])

    refute_nil entity(@tool['id'])
  end

  def test_split_returns_pieces
    pro_only!
    results = call('solid_split', target_id: @target['id'], tool_id: @tool['id'])['results']

    refute_empty results
  end

  def test_non_pro_gets_pro_required
    skip('only meaningful outside SketchUp Pro') if Sketchup.is_pro?

    assert_raises(Protocol::ProRequired) do
      call('solid_union', target_id: @target['id'], tool_id: @tool['id'])
    end
  end

  def test_not_a_solid_fails
    pro_only!
    open_group = Sketchup.active_model.entities.add_group
    open_group.entities.add_face([0, 0, 5], [1, 0, 5], [1, 1, 5])

    assert_raises(Protocol::OperationFailed) do
      call('solid_union', target_id: @target['id'], tool_id: open_group.persistent_id)
    end
  end

  def test_outer_shell
    result = call('outer_shell', ids: [@target['id'], @tool['id']])['result']

    assert_in_delta 12.0, volume_in_cubic_meters(entity(result['id'])), 1e-6
  end

  def test_subtract_keeps_the_target_name_and_reports_replaced_ids
    pro_only!
    entity(@target['id']).name = 'Muro'
    result = call('solid_subtract', target_id: @target['id'], tool_id: @tool['id'])

    assert_equal 'Muro', entity(result['result']['id']).name
    assert_includes result['replaced_ids'], @tool['id']
  end

  def test_check_clashes_finds_the_overlap
    result = call('check_clashes')

    assert_equal 1, result['crossing'].size
    clash = result['crossing'].first
    assert_equal [1.0, 2.0, 2.0], clash['overlap_size']
    assert_equal Sketchup.is_pro?, clash['exact']
    assert_in_delta 4.0, clash['volume'], 1e-6 if Sketchup.is_pro?
    assert_equal 2, Sketchup.active_model.entities.grep(Sketchup::Group).size
  end

  def test_check_clashes_reports_touching_apart
    call('move_entities', ids: [@tool['id']], vector: [1, 0, 0])
    result = call('check_clashes')

    assert_empty result['crossing']
    assert_equal 1, result['touching'].size
  end

  def test_check_clashes_sees_past_the_box_of_an_l
    pro_only!
    reset_model
    outline = [[0, 0, 0], [4, 0, 0], [4, 1, 0], [1, 1, 0], [1, 4, 0], [0, 4, 0]]
    call('create_extrusion', points: outline, distance: 1, name: 'L')
    box(origin: [2, 2, 0])
    result = call('check_clashes')

    assert_empty result['crossing']
    assert_equal 1, result['box_overlap_only'].size
  end

  def test_check_clashes_measures_pieces_in_different_groups
    pro_only!
    wing = call('create_group', ids: [@tool['id']], name: 'Ala')['group']
    call('move_entities', ids: [wing['id']], vector: [0, 0, 0.5])
    inner = call('find_entities', type: 'group', within_id: wing['id'])['entities'].first
    result = call('check_clashes', ids: [@target['id'], inner['id']])

    assert_equal 1, result['crossing'].size
    assert_in_delta 3.0, result['crossing'].first['volume'], 1e-6
    assert_equal 2, Sketchup.active_model.entities.grep(Sketchup::Group).size
  end
end
