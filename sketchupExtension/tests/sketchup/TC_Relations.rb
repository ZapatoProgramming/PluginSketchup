# frozen_string_literal: true

require_relative 'test_helper'

class TC_Relations < TestUp::TestCase
  include AgentBridgeTestHelper

  def setup
    reset_model
  end

  def ids_in(list)
    list.map { |item| item['id'] }
  end

  # --- find_adjacent -------------------------------------------------------

  def test_find_adjacent_separates_touching_and_crossing
    a = box
    touching = box(origin: [1, 0, 0])
    crossing = box(origin: [0.5, 0, 0.5])
    far = box(origin: [5, 0, 0])
    result = call('find_adjacent', id: a['id'])

    assert_includes ids_in(result['touching']), touching['id']
    assert_includes ids_in(result['crossing']), crossing['id']
    refute_includes ids_in(result['touching'] + result['crossing']), far['id']
  end

  def test_find_adjacent_deep_looks_inside_groups
    a = box
    beam = box(origin: [1, 0, 0])
    wing = call('create_group', ids: [beam['id']], name: 'Ala')['group']
    inner = call('find_entities', type: 'group', within_id: wing['id'])['entities'].first

    assert_equal [wing['id']], ids_in(call('find_adjacent', id: a['id'])['touching'])
    assert_includes ids_in(call('find_adjacent', id: a['id'], deep: true)['touching']), inner['id']
  end

  def test_find_adjacent_leaves_hidden_pieces_out
    a = box
    hidden = box(origin: [1, 0, 0])
    call('create_tag', name: 'Anterior', visible: false)
    call('assign_tag', ids: [hidden['id']], tag: 'Anterior')

    assert_empty call('find_adjacent', id: a['id'])['touching']
    assert_equal [hidden['id']], ids_in(call('find_adjacent', id: a['id'], include_hidden: true)['touching'])
  end

  # --- check_orphans -------------------------------------------------------

  def site
    slab = call('create_box', origin: [0, 0, 0], width: 10, depth: 10, height: 0.2)['group']
    wall = call('create_box', origin: [1, 1, 0.2], width: 0.2, depth: 4, height: 3)['group']
    [slab, wall]
  end

  def test_check_orphans_finds_isolated_floating_and_sunk_pieces
    slab, wall = site
    column = call('create_box', origin: [20, 20, 0], width: 0.3, depth: 0.3, height: 3)['group']
    flying = call('create_box', origin: [30, 0, 5], width: 1, depth: 1, height: 1)['group']
    sunk = call('create_box', origin: [40, 0, -1], width: 1, depth: 1, height: 0.5)['group']
    result = call('check_orphans')

    assert_equal [column['id'], flying['id'], sunk['id']].sort, ids_in(result['isolated']).sort
    assert_equal [flying['id']], ids_in(result['floating'])
    assert_in_delta 5.0, result['floating'].first['height_above_ground'], 1e-6
    assert_equal [sunk['id']], ids_in(result['below_ground'])
    refute_includes ids_in(result['isolated']), slab['id']
    refute_includes ids_in(result['isolated']), wall['id']
  end

  def test_check_orphans_by_proposal
    site
    call('create_box', origin: [3, 1, 0.2], width: 0.2, depth: 4, height: 3, proposal: 'B')
    beam = call('create_box', origin: [3, 1, 5], width: 0.2, depth: 4, height: 0.3, proposal: 'B')['group']
    result = call('check_orphans', proposal: 'B')

    assert_equal 2, result['checked']
    assert_equal [beam['id']], ids_in(result['floating'])
  end

  def test_check_orphans_a_covered_piece_is_not_isolated
    column = call('create_box', origin: [0, 0, 0], width: 0.3, depth: 0.3, height: 3)['group']
    call('create_box', origin: [-1, -1, 3.5], width: 3, depth: 3, height: 0.2)

    refute_includes ids_in(call('check_orphans')['isolated']), column['id']
  end
end
