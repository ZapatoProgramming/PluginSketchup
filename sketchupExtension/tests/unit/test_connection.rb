# frozen_string_literal: true

require 'socket'
require_relative 'test_helper'

class TestConnection < Minitest::Test
  Transport = AgentBridge::Transport

  def setup
    @client, server_side = Socket.pair(:UNIX, :STREAM)
    @connection = Transport::Connection.new(server_side, max_line_bytes: 16)
  end

  def teardown
    @client.close unless @client.closed?
    @connection.close
  end

  def test_returns_nothing_until_a_line_is_complete
    @client.write('hel')

    assert_equal [], @connection.read_lines
  end

  def test_joins_fragments_and_strips_crlf
    @client.write('hel')
    @connection.read_lines
    @client.write("lo\r\n")

    assert_equal ['hello'], @connection.read_lines
  end

  def test_skips_blank_lines
    @client.write("\n  \r\nping\n")

    assert_equal ['ping'], @connection.read_lines
  end

  def test_lines_are_utf8
    @client.write("ñandú\n")

    line = @connection.read_lines.first
    assert_equal Encoding::UTF_8, line.encoding
    assert_equal 'ñandú', line
  end

  def test_invalid_utf8_line_is_passed_through_untouched
    @client.write("\xFF ok\n".b)

    line = @connection.read_lines.first
    assert_equal "\xFF ok".b, line.b
    refute line.valid_encoding?
  end

  def test_raises_when_line_exceeds_limit
    @client.write('x' * 20)

    assert_raises(Transport::LineTooLong) { @connection.read_lines }
  end

  def test_send_line_and_flush_deliver_newline_terminated_data
    @connection.send_line('pong')
    @connection.flush

    assert_equal "pong\n", @client.read_nonblock(100)
    refute @connection.pending_output?
  end

  def test_eof_closes_connection
    @client.close
    @connection.read_lines

    assert @connection.closed?
  end

  def test_close_after_flush_closes_once_output_is_sent
    @connection.send_line('bye')
    @connection.close_after_flush!
    @connection.flush

    assert @connection.closed?
    assert_equal "bye\n", @client.read_nonblock(100)
  end
end
