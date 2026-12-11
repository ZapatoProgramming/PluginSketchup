# frozen_string_literal: true

require_relative 'test_helper'

class TestDispatcher < Minitest::Test
  Dispatch = AgentBridge::Dispatch

  # Context stand-in that records the operations it was asked to wrap.
  class FakeContext
    attr_reader :operations

    def initialize
      @operations = []
    end

    def operation(name)
      @operations << name
      yield
    end
  end

  # Model stand-in that records the undo-stack calls.
  class FakeModel
    attr_reader :calls

    def initialize
      @calls = []
    end

    def start_operation(name, disable_ui)
      @calls << [:start, name, disable_ui]
    end

    def commit_operation
      @calls << [:commit]
    end

    def abort_operation
      @calls << [:abort]
    end
  end

  class Sample < Dispatch::CommandGroup
    desc 'Add two numbers.'
    param :a, :integer
    param :b, :integer, default: 1
    def add(a:, b:)
      a + b
    end

    desc 'Change something.'
    mutates
    def change
      :changed
    end

    desc 'Who am I.'
    def whoami
      context
    end
  end

  def setup
    @context = FakeContext.new
    registry = Dispatch::Registry.new.register(Sample)
    @dispatcher = Dispatch::Dispatcher.new(registry, -> { @context })
  end

  def test_calls_the_method_with_coerced_keyword_arguments
    assert_equal 3, @dispatcher.call('add', 'a' => 2)
    assert_equal 7, @dispatcher.call('add', 'a' => 2, 'b' => 5)
  end

  def test_mutating_command_runs_inside_an_operation
    assert_equal :changed, @dispatcher.call('change', {})
    assert_equal ['Agent: change'], @context.operations
  end

  def test_read_only_command_runs_outside_operations
    @dispatcher.call('add', 'a' => 1)

    assert_empty @context.operations
  end

  def test_command_receives_the_context
    assert_same @context, @dispatcher.call('whoami', {})
  end

  def test_nil_params_are_treated_as_empty
    assert_equal :changed, @dispatcher.call('change', nil)
  end

  def test_unknown_method
    assert_raises(AgentBridge::Protocol::MethodNotFound) { @dispatcher.call('nope', {}) }
  end

  def test_operation_commits_on_success
    model = FakeModel.new

    assert_equal 42, Dispatch::Operation.run(model, 'Agent: x') { 42 }
    assert_equal [[:start, 'Agent: x', true], [:commit]], model.calls
  end

  def test_operation_aborts_and_reraises_on_error
    model = FakeModel.new

    assert_raises(RuntimeError) { Dispatch::Operation.run(model, 'Agent: x') { raise 'boom' } }
    assert_equal [[:start, 'Agent: x', true], [:abort]], model.calls
  end
end
