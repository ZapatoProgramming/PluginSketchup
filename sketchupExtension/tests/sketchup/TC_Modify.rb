# frozen_string_literal: true

require_relative 'test_helper'

class TC_Modify < TestUp::TestCase
  include AgentBridgeTestHelper

  Protocol = AgentBridge::Protocol

  def setup
    reset_model
  end

  def faces
    Sketchup.active_model.entities.grep(Sketchup::Face)
  end

  def test_push_pull_extrudes_along_the_normal
    face = rectangle
    call('push_pull', face_id: face['id'], distance: 2)

    assert_equal 6, faces.size
    assert_in_delta 2.0 * AgentBridgeTestHelper::INCHES_PER_METER, Sketchup.active_model.bounds.max.z, 1e-6
  end

  def test_negative_push_pull_goes_the_other_way
    face = rectangle
    call('push_pull', face_id: face['id'], distance: -2)

    assert_in_delta(-2.0 * AgentBridgeTestHelper::INCHES_PER_METER, Sketchup.active_model.bounds.min.z, 1e-6)
  end

  def test_follow_me_sweeps_a_circle_along_a_line
    circle = call('create_circle', center: [0, 0, 0], radius: 0.1, normal: [1, 0, 0])
    path = call('create_line', points: [[0, 0, 0], [2, 0, 0]])['edges']

    result = call('follow_me', face_id: circle['face']['id'], path_ids: path.map { |edge| edge['id'] })
    refute_empty result['created']
  end

  def test_offset_face_inward
    face = rectangle(width: 2, height: 2)

    refute_empty call('offset_face', face_id: face['id'], distance: 0.5)['created']

    # The original face splits into a 3 m² ring and a 1 m² inner square.
    areas = call('find_entities', type: 'face')['entities'].map { |e| e['area'] }.sort
    assert_equal 2, areas.size
    assert_in_delta 1.0, areas[0], 1e-6
    assert_in_delta 3.0, areas[1], 1e-6
  end

  def test_offset_face_too_large_fails
    face = rectangle(width: 2, height: 2)

    assert_raises(Protocol::OperationFailed) { call('offset_face', face_id: face['id'], distance: 1.5) }
  end

  def test_move_group
    group = box
    moved = call('move_entities', ids: [group['id']], vector: [1, 0, 0])['entities'].first

    assert_equal [1.0, 0.0, 0.0], moved['origin']
  end

  def test_rotate_group_quarter_turn
    group = box(width: 2, depth: 1)
    call('rotate_entities', ids: [group['id']], center: [0, 0, 0], angle: 90)

    bounds = entity(group['id']).bounds
    assert_in_delta(-1.0 * AgentBridgeTestHelper::INCHES_PER_METER, bounds.min.x, 1e-6)
    assert_in_delta 2.0 * AgentBridgeTestHelper::INCHES_PER_METER, bounds.max.y, 1e-6
  end

  def test_scale_doubles_bounds
    group = box
    call('scale_entities', ids: [group['id']], origin: [0, 0, 0], factor: 2)

    assert_in_delta 8.0, volume_in_cubic_meters(entity(group['id'])), 1e-6
  end

  def test_delete_entities
    face = rectangle
    call('delete_entities', ids: [face['id']])

    assert_empty faces
  end

  def test_mixed_parents_are_invalid
    group = box
    inner_face = entity(group['id']).definition.entities.grep(Sketchup::Face).first
    loose = rectangle(origin: [5, 0, 0])

    assert_raises(Protocol::InvalidParams) do
      call('move_entities', ids: [inner_face.persistent_id, loose['id']], vector: [1, 0, 0])
    end
  end

  def test_intersect_faces_adds_edges
    first = rectangle(width: 2, height: 2)
    call('push_pull', face_id: first['id'], distance: 2)
    crossing = call('create_rectangle', origin: [1, -1, 1], width: 2, height: 2, normal: [0, 0, 1])['face']

    created = call('intersect_faces', ids: [crossing['id']])['created']
    refute_empty created
  end

  # Box B inside group A, and A turned a quarter turn and moved: B's own
  # axes no longer match the model's.
  def nested_box
    outer = call('create_group', ids: [box['id']], name: 'A')['group']
    call('rotate_entities', ids: [outer['id']], center: [0, 0, 0], angle: 90)
    call('move_entities', ids: [outer['id']], vector: [10, 0, 0])
    # Look the inner box up again rather than trust its id across add_group.
    inner = call('find_entities', type: 'group', within_id: outer['id'])['entities'].first
    [outer, inner]
  end

  def test_nested_results_are_in_model_coordinates
    _outer, inner = nested_box
    bounds = call('get_entity', id: inner['id'])['bounds']

    assert_in_delta 9.0, bounds['min'][0], 1e-6
    assert_in_delta 10.0, bounds['max'][0], 1e-6
    assert_in_delta 0.0, bounds['min'][1], 1e-6
  end

  def test_move_nested_entity_along_model_x
    _outer, inner = nested_box
    moved = call('move_entities', ids: [inner['id']], vector: [1, 0, 0])['entities'].first

    assert_in_delta 10.0, moved['bounds']['min'][0], 1e-6
    assert_in_delta 0.0, moved['bounds']['min'][1], 1e-6
  end

  def test_scale_nested_entity_from_a_model_point
    _outer, inner = nested_box
    scaled = call('scale_entities', ids: [inner['id']], origin: [9, 0, 0], factor: [2, 1, 1])['entities'].first

    assert_in_delta 11.0, scaled['bounds']['max'][0], 1e-6
    assert_in_delta 1.0, scaled['bounds']['max'][1], 1e-6
  end

  def test_local_true_keeps_the_old_behaviour
    _outer, inner = nested_box
    moved = call('move_entities', ids: [inner['id']], vector: [1, 0, 0], local: true)['entities'].first

    # One step along A's x axis, which now points along model y.
    assert_in_delta 1.0, moved['bounds']['min'][1], 1e-6
  end

  def test_push_pull_as_group_leaves_the_face
    face = rectangle(width: 2, height: 3)
    result = call('push_pull', face_id: face['id'], distance: 1, as_group: true, name: 'Volumen')

    assert entity(face['id']).valid?
    group = entity(result['group']['id'])
    assert_equal 'Volumen', group.name
    assert_in_delta 6.0, volume_in_cubic_meters(group), 1e-6
  end

  def test_array_copies
    group = box
    call('apply_material', ids: [group['id']], material: create_red)
    copies = call('array_copies', id: group['id'], count: 3, offset: [2, 0, 0])['copies']

    assert_equal 3, copies.size
    assert_equal [6.0, 0.0, 0.0], copies.last['origin']
    assert(copies.all? { |copy| copy['material'] == 'Rojo' })
  end

  def create_red
    call('create_material', name: 'Rojo', color: '#ff0000')['material']['name']
  end
end
