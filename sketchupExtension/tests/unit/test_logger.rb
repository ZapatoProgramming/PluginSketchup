# frozen_string_literal: true

require 'stringio'
require_relative 'test_helper'

class TestLogger < Minitest::Test
  # Like SketchUp 2027's Ruby Console: $stdout accepts #write but its #puts
  # is private.
  class PrivatePutsConsole
    attr_reader :lines

    def initialize
      @lines = []
    end

    def write(*parts)
      @lines << parts.join
    end

    private

    def puts(line)
      @lines << line
    end
  end

  def with_stdout(io)
    original = $stdout
    $stdout = io
    yield
  ensure
    $stdout = original
  end

  def test_writes_to_a_console_whose_puts_is_private
    console = PrivatePutsConsole.new

    with_stdout(console) { AgentBridge::Logger.new.info('listening') }

    assert_equal ['[AgentBridge] listening'], console.lines
  end

  def test_writes_errors_to_a_given_io
    io = StringIO.new

    AgentBridge::Logger.new(io).error('boom')

    assert_equal "[AgentBridge] ERROR: boom\n", io.string
  end
end
