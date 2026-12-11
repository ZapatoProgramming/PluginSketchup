# frozen_string_literal: true

require_relative 'test_helper'

class TC_Read < TestUp::TestCase
  include AgentBridgeTestHelper

  def setup
    reset_model
  end

  def test_get_model_info_counts_the_active_context
    rectangle

    info = call('get_model_info')
    assert_equal 1, info['counts']['faces']
    assert_equal 4, info['counts']['edges']
    assert_equal 'm', info['protocol_units']
  end

  def test_find_entities_by_type
    rectangle

    result = call('find_entities', type: 'face')
    assert_equal 1, result['total']
    assert_equal 'face', result['entities'].first['type']
  end

  def test_find_entities_by_tag_and_material
    face = rectangle
    rectangle(origin: [5, 0, 0])
    call('create_tag', name: 'Walls')
    call('create_material', name: 'Brick', color: '#aa3300')
    call('assign_tag', ids: [face['id']], tag: 'Walls')
    call('apply_material', ids: [face['id']], material: 'Brick')

    assert_equal [face['id']], call('find_entities', tag: 'Walls')['entities'].map { |e| e['id'] }
    assert_equal [face['id']], call('find_entities', material: 'Brick')['entities'].map { |e| e['id'] }
  end

  def test_find_entities_limit_and_offset
    3.times { |i| rectangle(origin: [i * 5, 0, 0]) }

    page = call('find_entities', type: 'face', limit: 2, offset: 1)
    assert_equal 3, page['total']
    assert_equal 2, page['entities'].size
  end

  def test_find_entities_recursive_and_within
    group = box
    assert_equal 0, call('find_entities', type: 'face')['total']
    assert_equal 6, call('find_entities', type: 'face', recursive: true)['total']
    assert_equal 6, call('find_entities', type: 'face', within_id: group['id'])['total']
  end

  def test_set_and_get_selection
    face = rectangle

    assert_equal 1, call('set_selection', ids: [face['id']])['count']
    assert_equal [face['id']], call('get_selection')['entities'].map { |e| e['id'] }
    assert_equal 0, call('set_selection', ids: [])['count']
  end

  def test_get_entity_returns_face_vertices
    face = rectangle

    detail = call('get_entity', id: face['id'])
    assert_equal 4, detail['vertices'].size
    assert_equal [], detail['holes']
  end
end
