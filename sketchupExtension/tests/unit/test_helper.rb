# frozen_string_literal: true

# Pure-Ruby tests: they load only the layers that do not depend on SketchUp.
# Run from sketchupExtension/:
#   ruby -Isrc -Itests/unit tests/unit/run_all.rb

require 'minitest/autorun'
require 'json'

$LOAD_PATH.unshift(File.expand_path('../../src', __dir__))

require 'agent_bridge/logger'
require 'agent_bridge/protocol/handler'
require 'agent_bridge/transport/server'
require 'agent_bridge/dispatch/dispatcher'
require 'agent_bridge/support/units'
require 'agent_bridge/support/polygon_offset'

# Records log lines instead of printing them.
class FakeLogger
  attr_reader :infos, :errors

  def initialize
    @infos = []
    @errors = []
  end

  def info(message)
    @infos << message
  end

  def error(message)
    @errors << message
  end
end
