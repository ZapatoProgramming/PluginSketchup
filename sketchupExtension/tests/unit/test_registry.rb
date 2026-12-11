# frozen_string_literal: true

require_relative 'test_helper'

class TestRegistry < Minitest::Test
  Dispatch = AgentBridge::Dispatch

  class First < Dispatch::CommandGroup
    desc 'Ping.'
    def ping; end
  end

  class Duplicate < Dispatch::CommandGroup
    desc 'Ping again.'
    def ping; end
  end

  def test_fetch_returns_the_spec
    registry = Dispatch::Registry.new.register(First)

    assert_equal First, registry.fetch('ping').group
    assert_equal ['ping'], registry.names
  end

  def test_duplicate_names_are_rejected
    registry = Dispatch::Registry.new.register(First)

    assert_raises(ArgumentError) { registry.register(Duplicate) }
  end

  def test_unknown_name_raises_method_not_found
    error = assert_raises(AgentBridge::Protocol::MethodNotFound) do
      Dispatch::Registry.new.fetch('nope')
    end

    assert_equal({ method: 'nope' }, error.data)
  end

  def test_schemas
    assert_equal ['ping'], Dispatch::Registry.new.register(First).schemas.map { |s| s[:name] }
  end
end
