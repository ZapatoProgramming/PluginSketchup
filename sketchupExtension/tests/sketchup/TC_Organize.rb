# frozen_string_literal: true

require 'tmpdir'
require_relative 'test_helper'

class TC_Organize < TestUp::TestCase
  include AgentBridgeTestHelper

  Protocol = AgentBridge::Protocol

  def setup
    reset_model
  end

  # create_rectangle returns the edges next to the face, not inside it.
  def loose_face_ids
    created = call('create_rectangle', origin: [0, 0, 0], width: 1, height: 1)
    [created['face']['id']] + created['edges'].map { |edge| edge['id'] }
  end

  # --- groups and components ---------------------------------------------

  def test_create_group_with_name
    group = call('create_group', ids: loose_face_ids, name: 'Desk')['group']

    assert_equal 'group', group['type']
    assert_equal 'Desk', group['name']
  end

  def test_create_component_and_place_another
    created = call('create_component', ids: loose_face_ids, name: 'Tile')

    assert_equal 'Tile', created['definition']
    call('place_component', definition: 'Tile', position: [3, 0, 0], rotation: 45)
    assert_equal 2, call('list_components')['components'].first['instances']
  end

  def test_place_unknown_component
    assert_raises(Protocol::EntityNotFound) { call('place_component', definition: 'Nope', position: [0, 0, 0]) }
  end

  def test_explode_returns_loose_entities
    group = box

    created = call('explode', id: group['id'])['created']
    assert_equal 6, created.count { |e| e['type'] == 'face' }
  end

  # --- tags --------------------------------------------------------------

  def test_tag_lifecycle
    face = rectangle
    call('create_tag', name: 'Walls', color: [200, 0, 0])
    call('assign_tag', ids: [face['id']], tag: 'Walls')
    call('set_tag_visibility', name: 'Walls', visible: false)

    tag = call('list_tags')['tags'].find { |t| t['name'] == 'Walls' }
    assert_equal false, tag['visible']
    assert_equal '#c80000', tag['color']

    call('delete_tag', name: 'Walls')
    assert_equal 'Layer0', entity(face['id']).layer.name
  end

  def test_duplicate_tag_is_invalid
    call('create_tag', name: 'Walls')

    assert_raises(Protocol::InvalidParams) { call('create_tag', name: 'Walls') }
  end

  def test_unknown_tag
    face = rectangle

    assert_raises(Protocol::EntityNotFound) { call('assign_tag', ids: [face['id']], tag: 'Nope') }
  end

  def test_untagged_cannot_be_deleted
    assert_raises(Protocol::InvalidParams) { call('delete_tag', name: 'Layer0') }
  end

  # --- materials ---------------------------------------------------------

  def test_material_on_both_sides
    face = rectangle
    call('create_material', name: 'Glass', color: '#88ccff', alpha: 0.4)
    call('apply_material', ids: [face['id']], material: 'Glass', side: 'both')

    painted = entity(face['id'])
    assert_equal 'Glass', painted.material.name
    assert_equal 'Glass', painted.back_material.name
    material = call('list_materials')['materials'].find { |m| m['name'] == 'Glass' }
    assert_in_delta 0.4, material['alpha'], 1e-6
  end

  def test_unknown_material
    face = rectangle

    assert_raises(Protocol::EntityNotFound) { call('apply_material', ids: [face['id']], material: 'Nope') }
  end

  # --- scenes ------------------------------------------------------------

  def test_scene_lifecycle
    call('create_scene', name: 'Front')
    call('create_scene', name: 'Top')
    call('activate_scene', name: 'Front')

    scenes = call('list_scenes')['scenes']
    assert_equal %w[Front Top], scenes.map { |s| s['name'] }
    assert(scenes.find { |s| s['name'] == 'Front' }['selected'])

    call('delete_scene', name: 'Top')
    assert_equal ['Front'], call('list_scenes')['scenes'].map { |s| s['name'] }
  end

  def test_unknown_scene
    assert_raises(Protocol::EntityNotFound) { call('activate_scene', name: 'Nope') }
  end

  def test_material_null_returns_to_default
    group = box
    call('create_material', name: 'Ladrillo', color: '#aa5533')
    call('apply_material', ids: [group['id']], material: 'Ladrillo')
    call('apply_material', ids: [group['id']], material: nil)

    assert_nil entity(group['id']).material
  end

  def test_material_must_be_given
    group = box

    assert_raises(Protocol::InvalidParams) { call('apply_material', ids: [group['id']]) }
  end

  def test_create_component_insertion_point_is_the_min_corner
    group = box(origin: [3, 4, 0])
    result = call('create_component', ids: [group['id']], name: 'Caja')

    assert_equal [3.0, 4.0, 0.0], result['instance']['origin']
    placed = call('place_component', definition: 'Caja', position: [10, 0, 0])['instance']
    assert_equal [10.0, 0.0, 0.0], placed['bounds']['min']
  end

  def test_copy_entities_rotates_about_the_center_and_moves
    group = box(width: 4, depth: 2, height: 1)
    entity(group['id']).name = 'Cubierta'
    copy = call('copy_entities', ids: [group['id']], rotation: 90, vector: [10, 0, 0])['copies'].first

    # 4 x 2 turned about its center (2, 1): x 1..3, y -1..3, then 10 m along x.
    assert_equal 'Cubierta', copy['name']
    assert_in_delta 11.0, copy['bounds']['min'][0], 1e-6
    assert_in_delta 13.0, copy['bounds']['max'][0], 1e-6
    assert_in_delta(-1.0, copy['bounds']['min'][1], 1e-6)
    assert entity(group['id']).valid?
  end

  def test_copy_entities_group_copy_is_independent
    group = box
    copy = call('copy_entities', ids: [group['id']], vector: [3, 0, 0])['copies'].first

    refute_equal entity(group['id']).definition, entity(copy['id']).definition
  end

  def test_copy_entities_mirror
    group = box(origin: [2, 0, 0], width: 1, depth: 1, height: 1)
    copy = call('copy_entities', ids: [group['id']], mirror: 'x', center: [0, 0, 0])['copies'].first

    assert_in_delta(-3.0, copy['bounds']['min'][0], 1e-6)
    assert_in_delta(-2.0, copy['bounds']['max'][0], 1e-6)
  end

  def test_load_component_from_a_skp_file
    group = box(width: 1, depth: 2, height: 3)
    instance = call('create_component', ids: [group['id']], name: 'Arbol')['instance']
    path = File.join(Dir.tmpdir, "agent_bridge_test_#{Process.pid}.skp")
    entity(instance['id']).definition.save_as(path)

    result = call('load_component', path: path, position: [5, 5, 0])
    assert_equal [1.0, 2.0, 3.0], result['size']
    assert_equal [5.0, 5.0, 0.0], result['instance']['bounds']['min']
  ensure
    File.delete(path) if path && File.exist?(path)
  end

  def test_load_component_rejects_other_files
    assert_raises(Protocol::InvalidParams) { call('load_component', path: '/tmp/arbol.obj') }
    assert_raises(Protocol::EntityNotFound) { call('load_component', path: '/tmp/no_existe_123.skp') }
  end

  def test_create_scene_reports_the_tags_it_hides
    call('create_tag', name: 'Temporal', visible: false)
    scene = call('create_scene', name: 'Vista')['scene']

    assert_includes scene['hidden_tags'], 'Temporal'
  end

  def test_update_scene_hides_a_tag_only_in_the_scene
    call('create_tag', name: 'Marcadores')
    call('create_scene', name: 'Vista')
    scene = call('update_scene', name: 'Vista', hide_tags: ['Marcadores'])['scene']

    assert_includes scene['hidden_tags'], 'Marcadores'
    assert(call('list_tags')['tags'].find { |tag| tag['name'] == 'Marcadores' }['visible'])
  end

  def test_update_scene_stores_the_current_tag_visibility
    call('create_tag', name: 'Obra')
    call('create_scene', name: 'Vista')
    call('set_tag_visibility', name: 'Obra', visible: false)
    scene = call('update_scene', name: 'Vista', tags: true)['scene']

    assert_includes scene['hidden_tags'], 'Obra'
  end

  def test_update_scene_renames_and_rejects_taken_names
    call('create_scene', name: 'A')
    call('create_scene', name: 'B')

    assert_raises(Protocol::InvalidParams) { call('update_scene', name: 'A', new_name: 'B') }
    assert_equal 'Planta', call('update_scene', name: 'A', new_name: 'Planta')['scene']['name']
  end

  def test_copy_entities_mirror_turns_the_faces_out
    group = box(origin: [2, 0, 0], width: 1, depth: 2, height: 3)
    result = call('copy_entities', ids: [group['id']], mirror: 'x', center: [0, 0, 0])
    copy = entity(result['copies'].first['id'])
    placement = copy.transformation
    center = copy.bounds.center.transform(placement)

    assert_kind_of Integer, result['faces_reversed']
    m = placement.to_a
    refute_operator Geom::Vector3d.new(m[0], m[1], m[2]).dot(Geom::Vector3d.new(m[4], m[5], m[6]).cross(Geom::Vector3d.new(m[8], m[9], m[10]))), :<, 0
    copy.definition.entities.grep(Sketchup::Face).each do |face|
      outward = face.bounds.center.transform(placement) - center
      assert_operator face.normal.transform(placement).dot(outward), :>, 0
    end
  end

  def test_copy_entities_takes_a_piece_out_of_its_group
    wall = box(width: 4, depth: 0.2, height: 3)
    wing = call('create_group', ids: [wall['id']], name: 'Ala')['group']
    call('move_entities', ids: [wing['id']], vector: [10, 0, 0])
    inner = call('find_entities', type: 'group', within_id: wing['id'])['entities'].first

    copy = call('copy_entities', ids: [inner['id']], vector: [0, 5, 0])['copies'].first

    assert_equal Sketchup.active_model, entity(copy['id']).parent
    assert_equal [10.0, 5.0, 0.0], copy['bounds']['min']
    assert_equal 1, entity(wing['id']).definition.entities.grep(Sketchup::Group).size
  end

  def test_copy_entities_needs_within_id_inside_a_shared_component
    group = box
    first = call('create_component', ids: [group['id']], name: 'Modulo')['instance']
    second = call('place_component', definition: 'Modulo', position: [5, 0, 0])['instance']
    inner = call('find_entities', type: 'group', within_id: first['id'])['entities'].first

    assert_raises(Protocol::InvalidParams) { call('copy_entities', ids: [inner['id']]) }
    copy = call('copy_entities', ids: [inner['id']], within_id: second['id'], vector: [0, 3, 0])['copies'].first
    assert_equal [5.0, 3.0, 0.0], copy['bounds']['min']
  end

  def test_load_component_refuses_network_paths
    assert_raises(Protocol::InvalidParams) { call('load_component', path: '//servidor/compartido/arbol.skp') }
  end
end
