# frozen_string_literal: true

# Shared helpers for the TestUp 2 suites in this folder. They run inside
# SketchUp with the Agent Bridge extension loaded.

require 'json'
require 'testup/testcase'

module AgentBridgeTestHelper
  INCHES_PER_METER = 39.37007874015748

  # Empty model, no scenes, no unused tags/materials/definitions.
  def reset_model
    model = Sketchup.active_model
    model.close_active while model.active_path
    model.selection.clear
    model.entities.clear!
    model.pages.to_a.each { |page| model.pages.erase(page) }
    model.layers.purge_unused
    model.materials.purge_unused
    model.definitions.purge_unused
  end

  def dispatcher
    @dispatcher ||= AgentBridge::App.build_dispatcher(units: 'm')
  end

  # Calls a command the way a client would: params and result go through
  # JSON, so results have string keys.
  def call(name, params = {})
    result = dispatcher.call(name, JSON.parse(JSON.generate(params)))
    JSON.parse(JSON.generate(result))
  end

  def entity(id)
    Sketchup.active_model.find_entity_by_persistent_id(id)
  end

  def rectangle(origin: [0, 0, 0], width: 1, height: 1)
    call('create_rectangle', origin: origin, width: width, height: height)['face']
  end

  def box(origin: [0, 0, 0], width: 1, depth: 1, height: 1)
    call('create_box', origin: origin, width: width, depth: depth, height: height)['group']
  end

  def volume_in_cubic_meters(container)
    container.volume / (INCHES_PER_METER**3)
  end
end
