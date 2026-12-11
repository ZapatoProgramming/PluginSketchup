# frozen_string_literal: true

require_relative 'test_helper'

class TC_System < TestUp::TestCase
  include AgentBridgeTestHelper

  def setup
    reset_model
  end

  def test_ping_reports_protocol_units
    result = call('ping')

    assert_equal true, result['pong']
    assert_equal 'm', result['protocol_units']
    assert_equal AgentBridge::VERSION, result['version']
  end

  def test_list_commands_describes_parameters
    commands = call('list_commands')['commands']
    rectangle = commands.find { |command| command['name'] == 'create_rectangle' }

    assert rectangle['mutates']
    assert_includes rectangle['params'].map { |param| param['name'] }, 'width'
  end

  def test_every_group_is_registered
    names = call('list_commands')['commands'].map { |command| command['name'] }

    %w[get_model_info create_box push_pull solid_union create_tag set_camera capture_view].each do |name|
      assert_includes names, name
    end
  end

  def test_unknown_method_raises_method_not_found
    assert_raises(AgentBridge::Protocol::MethodNotFound) { call('does_not_exist') }
  end

  def test_undo_reverts_the_last_command
    rectangle
    call('undo')

    assert_equal 0, Sketchup.active_model.entities.grep(Sketchup::Face).size
  end
end
