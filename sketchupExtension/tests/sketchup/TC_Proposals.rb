# frozen_string_literal: true

require_relative 'test_helper'

class TC_Proposals < TestUp::TestCase
  include AgentBridgeTestHelper

  Protocol = AgentBridge::Protocol

  def setup
    reset_model
  end

  def proposal_box(proposal, origin: [0, 0, 0])
    call('create_box', origin: origin, width: 1, depth: 1, height: 1, proposal: proposal)['group']
  end

  def proposals
    call('list_proposals')['proposals']
  end

  # --- marking -----------------------------------------------------------

  def test_create_box_stores_the_proposal
    group = proposal_box('B')

    assert_equal 'B', group['proposal']
    entry = proposals.first
    assert_equal ['B', 1, 'visible'], [entry['name'], entry['pieces'], entry['visibility']]
  end

  def test_proposal_needs_a_group
    assert_raises(Protocol::InvalidParams) do
      call('create_box', origin: [0, 0, 0], width: 1, depth: 1, height: 1, as_group: false, proposal: 'B')
    end
  end

  def test_list_proposals_reports_hidden_tags_and_scenes
    call('create_tag', name: 'Propuesta B', proposal: 'B')
    call('assign_tag', ids: [proposal_box('B')['id']], tag: 'Propuesta B')
    call('create_scene', name: 'Vista B', proposal: 'B')
    call('set_tag_visibility', name: 'Propuesta B', visible: false)
    entry = proposals.first

    assert_equal 'hidden', entry['visibility']
    assert_equal [{ 'name' => 'Propuesta B', 'visible' => false }], entry['tags']
    assert_equal ['Vista B'], entry['scenes']
  end

  def test_solid_result_keeps_the_proposal
    skip('needs SketchUp Pro') unless Sketchup.is_pro?
    target = proposal_box('B')
    tool = box(origin: [0.5, 0, 0])
    result = call('solid_subtract', target_id: target['id'], tool_id: tool['id'])['result']

    assert_equal 'B', result['proposal']
  end

  # --- purge -------------------------------------------------------------

  def test_purge_proposal_deletes_pieces_tags_and_scenes
    call('create_tag', name: 'Propuesta B', proposal: 'B')
    call('create_scene', name: 'Vista B', proposal: 'B')
    proposal_box('B')
    proposal_box('B', origin: [2, 0, 0])
    keep = box(origin: [5, 0, 0])
    result = call('purge_proposal', name: 'B')

    assert_equal 2, result['deleted_ids'].size
    assert_equal ['Propuesta B'], result['tags']
    assert_equal ['Vista B'], result['scenes']
    assert_nil Sketchup.active_model.layers['Propuesta B']
    assert_nil Sketchup.active_model.pages['Vista B']
    assert entity(keep['id']).valid?
    assert_empty proposals
  end

  def test_purge_proposal_moves_other_pieces_on_its_tag_to_untagged
    call('create_tag', name: 'Propuesta B', proposal: 'B')
    other = box(origin: [5, 0, 0])
    call('assign_tag', ids: [other['id']], tag: 'Propuesta B')
    proposal_box('B')

    assert_equal 1, call('purge_proposal', name: 'B')['moved_to_untagged']
    assert_equal Sketchup.active_model.layers[0], entity(other['id']).layer
  end

  def test_purge_unknown_proposal
    assert_raises(Protocol::EntityNotFound) { call('purge_proposal', name: 'Nope') }
  end

  # --- copies ------------------------------------------------------------

  def test_copy_entities_takes_the_new_tag_and_proposal
    call('create_tag', name: 'A')
    call('create_tag', name: 'B')
    original = proposal_box('A')
    call('assign_tag', ids: [original['id']], tag: 'A')
    copy = call('copy_entities', ids: [original['id']], vector: [3, 0, 0], tag: 'B', proposal: 'B')['copies'].first

    assert_equal ['B', 'B'], [copy['tag'], copy['proposal']]
    assert(entity(copy['id']).definition.entities.all? { |e| e.layer.name == 'B' })
    assert_equal 'A', entity(original['id']).layer.name
    assert(entity(original['id']).definition.entities.none? { |e| e.layer.name == 'B' })
  end

  def test_copy_entities_never_keeps_the_original_proposal
    copy = call('copy_entities', ids: [proposal_box('A')['id']], vector: [3, 0, 0])['copies'].first

    assert_nil copy['proposal']
  end

  def test_component_copy_with_tagged_contents_gets_its_own_definition
    call('create_tag', name: 'A')
    call('create_tag', name: 'B')
    inner = box
    call('assign_tag', ids: [inner['id']], tag: 'A')
    original = call('create_component', ids: [inner['id']], name: 'Modulo')['instance']
    result = call('copy_entities', ids: [original['id']], vector: [3, 0, 0], tag: 'B')
    copy = entity(result['copies'].first['id'])

    assert_equal 1, result['made_unique']
    refute_equal entity(original['id']).definition, copy.definition
    assert_equal 'B', copy.definition.entities.grep(Sketchup::Group).first.layer.name
    assert_equal 'A', entity(original['id']).definition.entities.grep(Sketchup::Group).first.layer.name
  end
end
