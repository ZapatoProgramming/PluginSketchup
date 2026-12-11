# frozen_string_literal: true

require_relative 'test_helper'

class TestJsonRpc < Minitest::Test
  JsonRpc = AgentBridge::Protocol::JsonRpc
  Protocol = AgentBridge::Protocol

  def test_parses_valid_request
    request = JsonRpc.parse('{"jsonrpc":"2.0","id":1,"method":"ping"}')

    assert_equal 1, request.id
    assert_equal 'ping', request.method_name
    assert_equal({}, request.params)
    refute request.notification?
  end

  def test_keeps_params_object
    request = JsonRpc.parse('{"jsonrpc":"2.0","id":"a","method":"create_box","params":{"width":2}}')

    assert_equal 'a', request.id
    assert_equal({ 'width' => 2 }, request.params)
  end

  def test_missing_id_is_notification
    request = JsonRpc.parse('{"jsonrpc":"2.0","method":"ping"}')

    assert request.notification?
  end

  def test_invalid_json_raises_parse_error
    assert_raises(Protocol::ParseError) { JsonRpc.parse('{oops') }
  end

  def test_non_object_json_raises_invalid_request
    ['[]', '42', '"x"'].each do |line|
      assert_raises(Protocol::InvalidRequest, line) { JsonRpc.parse(line) }
    end
  end

  def test_wrong_version_raises_invalid_request
    assert_raises(Protocol::InvalidRequest) do
      JsonRpc.parse('{"jsonrpc":"1.0","id":1,"method":"ping"}')
    end
  end

  def test_missing_method_raises_invalid_request
    assert_raises(Protocol::InvalidRequest) { JsonRpc.parse('{"jsonrpc":"2.0","id":1}') }
  end

  def test_invalid_utf8_raises_parse_error
    line = "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"\xFF\"}".b

    assert_raises(Protocol::ParseError) { JsonRpc.parse(line) }
  end

  def test_failure_serializes_code_message_data
    error = Protocol::EntityNotFound.new(data: { ids: [9] })

    expected = {
      'jsonrpc' => '2.0',
      'id' => 7,
      'error' => { 'code' => -32_001, 'message' => 'Entity not found', 'data' => { 'ids' => [9] } }
    }
    assert_equal expected, JSON.parse(JsonRpc.failure(7, error))
  end

  def test_failure_omits_nil_data
    body = JSON.parse(JsonRpc.failure(1, Protocol::MethodNotFound.new))

    refute body['error'].key?('data')
  end

  def test_success_serializes_result
    expected = { 'jsonrpc' => '2.0', 'id' => 3, 'result' => { 'ok' => true } }

    assert_equal expected, JSON.parse(JsonRpc.success(3, ok: true))
  end
end
