# frozen_string_literal: true

require 'tmpdir'
require_relative 'test_helper'

class TC_View < TestUp::TestCase
  include AgentBridgeTestHelper

  PNG_BASE64_PREFIX = 'iVBORw0KGgo'

  def setup
    reset_model
    box
  end

  def test_top_view_looks_down
    call('set_standard_view', view: 'top')

    direction = Sketchup.active_model.active_view.camera.direction
    assert_in_delta(-1.0, direction.z, 1e-6)
  end

  def test_set_camera_round_trip
    camera = call('set_camera', eye: [10, -10, 5], target: [0, 0, 0])['camera']

    assert_equal [10.0, -10.0, 5.0], camera['eye']
    assert_equal [0.0, 0.0, 0.0], call('get_camera')['camera']['target']
  end

  def test_set_camera_rejects_same_eye_and_target
    assert_raises(AgentBridge::Protocol::InvalidParams) do
      call('set_camera', eye: [1, 1, 1], target: [1, 1, 1])
    end
  end

  def test_zoom_to_entities_returns_camera
    face = rectangle(origin: [10, 10, 0])

    refute_nil call('zoom_to_entities', ids: [face['id']])['camera']['eye']
  end

  def test_capture_returns_png
    result = call('capture_view', width: 320, height: 200)

    assert_equal 'image/png', result['mime']
    assert result['base64'].start_with?(PNG_BASE64_PREFIX)
    assert_nil result['path']
  end

  def test_capture_save_path_keeps_the_file
    path = File.join(Dir.tmpdir, "agent_bridge_test_#{Process.pid}.png")
    result = call('capture_view', width: 320, height: 200, save_path: path)

    assert File.exist?(result['path'])
  ensure
    File.delete(path) if path && File.exist?(path)
  end

  def test_capture_view_hides_a_tag_only_for_the_capture
    call('create_tag', name: 'Nuevo')
    result = call('capture_view', width: 160, height: 100, hide_tags: ['Nuevo'])

    assert result['base64'].start_with?(PNG_BASE64_PREFIX)
    assert Sketchup.active_model.layers['Nuevo'].visible?
  end

  def test_capture_view_rejects_unknown_or_contradictory_tags
    call('create_tag', name: 'Nuevo')

    assert_raises(AgentBridge::Protocol::EntityNotFound) { call('capture_view', hide_tags: ['Nope']) }
    assert_raises(AgentBridge::Protocol::InvalidParams) { call('capture_view', show_tags: ['Nuevo'], hide_tags: ['Nuevo']) }
  end

  def test_capture_save_path_outside_the_allowed_folders_is_refused
    assert_raises(AgentBridge::Protocol::InvalidParams) { call('capture_view', save_path: '/etc/agent_bridge.png') }
    assert_raises(AgentBridge::Protocol::InvalidParams) { call('capture_view', save_path: '//servidor/compartido/iso.png') }
  end
end
