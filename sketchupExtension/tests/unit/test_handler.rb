# frozen_string_literal: true

require_relative 'test_helper'

class TestHandler < Minitest::Test
  Protocol = AgentBridge::Protocol

  # Dispatcher stand-in: runs the block given at construction.
  class FakeDispatcher
    attr_reader :calls

    def initialize(&behaviour)
      @behaviour = behaviour
      @calls = []
    end

    def call(method_name, params)
      @calls << [method_name, params]
      @behaviour.call(method_name, params)
    end
  end

  def setup
    @logger = FakeLogger.new
  end

  def handler(&behaviour)
    Protocol::Handler.new(FakeDispatcher.new(&behaviour), logger: @logger)
  end

  def test_returns_result_line
    response = handler { { ok: true } }.call('{"jsonrpc":"2.0","id":5,"method":"ping"}')

    body = JSON.parse(response)
    assert_equal 5, body['id']
    assert_equal({ 'ok' => true }, body['result'])
  end

  def test_passes_method_and_params_to_dispatcher
    dispatcher = FakeDispatcher.new { nil }
    Protocol::Handler.new(dispatcher, logger: @logger)
                     .call('{"jsonrpc":"2.0","id":1,"method":"create_box","params":{"width":2}}')

    assert_equal [['create_box', { 'width' => 2 }]], dispatcher.calls
  end

  def test_protocol_error_becomes_error_response
    response = handler { raise Protocol::MethodNotFound }.call('{"jsonrpc":"2.0","id":1,"method":"nope"}')

    assert_equal(-32_601, JSON.parse(response)['error']['code'])
  end

  def test_unexpected_exception_becomes_internal_error_and_is_logged
    response = handler { raise 'boom' }.call('{"jsonrpc":"2.0","id":1,"method":"ping"}')

    error = JSON.parse(response)['error']
    assert_equal(-32_603, error['code'])
    assert_equal 'boom', error['message']
    assert_equal 1, @logger.errors.size
  end

  def test_array_params_get_invalid_params_with_id
    response = handler { flunk 'dispatcher must not be called' }
               .call('{"jsonrpc":"2.0","id":4,"method":"ping","params":[1,2]}')

    body = JSON.parse(response)
    assert_equal 4, body['id']
    assert_equal(-32_602, body['error']['code'])
  end

  def test_notification_returns_nil
    assert_nil handler { { ok: true } }.call('{"jsonrpc":"2.0","method":"ping"}')
    assert_nil handler { raise 'boom' }.call('{"jsonrpc":"2.0","method":"ping"}')
  end

  def test_parse_error_has_null_id
    body = JSON.parse(handler { nil }.call('{oops'))

    assert_nil body['id']
    assert_equal(-32_700, body['error']['code'])
  end

  def test_oversized_line_response_is_invalid_request
    error = JSON.parse(handler { nil }.oversized_line_response)['error']

    assert_equal(-32_600, error['code'])
    assert_equal 'Line too long', error['message']
  end

  def test_accepts_only_lines_that_start_a_json_object
    subject = handler { nil }

    assert subject.accepts?('{"jsonrpc":"2.0","method":"ping","id":1}')
    assert subject.accepts?('  {"jsonrpc":"2.0"}')
    refute subject.accepts?('POST / HTTP/1.1')
    refute subject.accepts?('GET /?q={} HTTP/1.1')
    refute subject.accepts?("\xFF{".b)
  end

  def test_foreign_line_response_is_invalid_request
    error = JSON.parse(handler { nil }.foreign_line_response)['error']

    assert_equal(-32_600, error['code'])
  end
end
