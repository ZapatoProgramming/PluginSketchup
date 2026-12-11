# frozen_string_literal: true

require_relative 'test_helper'

class TestCommandGroup < Minitest::Test
  Dispatch = AgentBridge::Dispatch

  class Greetings < Dispatch::CommandGroup
    desc 'Say hello.'
    param :name, :string
    param :shout, :boolean, default: false
    def hello(name:, shout:)
      shout ? "HELLO #{name}" : "hello #{name}"
    end

    desc 'Forget everything.'
    mutates
    def forget
      :forgotten
    end

    def helper
      :not_a_command
    end
  end

  class Others < Dispatch::CommandGroup
    desc 'Other command.'
    def other; end
  end

  def test_desc_param_and_mutates_bind_to_the_next_method
    hello, forget = Greetings.commands

    assert_equal 'hello', hello.name
    assert_equal 'Say hello.', hello.description
    refute hello.mutates
    assert_equal %i[name shout], hello.params.map(&:name)
    assert_equal 'forget', forget.name
    assert forget.mutates
  end

  def test_methods_without_desc_are_not_commands
    refute_includes Greetings.commands.map(&:name), 'helper'
  end

  def test_groups_do_not_share_commands
    assert_equal ['other'], Others.commands.map(&:name)
    assert_equal Others, Others.commands.first.group
  end

  def test_param_without_desc_is_an_error
    assert_raises(ArgumentError) do
      Class.new(Dispatch::CommandGroup) do
        param :x, :string
        def orphan(x:); end
      end
    end
  end

  def test_schema
    schema = Greetings.commands.first.to_schema

    assert_equal 'hello', schema[:name]
    assert_equal false, schema[:mutates]
    assert_equal({ name: 'name', type: 'string', required: true }, schema[:params].first)
    assert_equal({ name: 'shout', type: 'boolean', required: false, default: false }, schema[:params].last)
  end
end
