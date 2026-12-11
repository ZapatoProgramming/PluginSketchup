# frozen_string_literal: true

require 'socket'
require_relative 'test_helper'

class TestServer < Minitest::Test
  Transport = AgentBridge::Transport
  MAX_TICKS = 2_000

  # Handler stand-in: echoes lines unless the block decides otherwise.
  class FakeHandler
    def initialize(&behaviour)
      @behaviour = behaviour || ->(line) { line }
    end

    def call(line)
      @behaviour.call(line)
    end

    def accepts?(line)
      !line.start_with?('POST ', 'GET ')
    end

    def oversized_line_response
      'TOO LONG'
    end

    def foreign_line_response
      'FOREIGN'
    end
  end

  def setup
    @logger = FakeLogger.new
    @clients = []
    @buffers = Hash.new { |hash, key| hash[key] = String.new }
  end

  def teardown
    @clients.each { |client| client.close unless client.closed? }
    @server&.stop
  end

  def start_server(max_line_bytes: 1_048_576, &behaviour)
    @server = Transport::Server.new(
      handler: FakeHandler.new(&behaviour), logger: @logger, port: 0, max_line_bytes: max_line_bytes
    )
    @server.start
    @server
  end

  def connect
    client = TCPSocket.new('127.0.0.1', @server.port)
    @clients << client
    tick_until { @server.connection_count == @clients.count { |c| !c.closed? } }
    client
  end

  def tick_until
    MAX_TICKS.times do
      @server.tick
      return if yield

      sleep 0.001
    end
    flunk 'condition not met in time'
  end

  # Reads `count` lines from the client, ticking the server meanwhile.
  def read_lines(client, count)
    buffer = @buffers[client]
    tick_until do
      drain(client, buffer)
      buffer.count("\n") >= count
    end
    Array.new(count) { buffer.slice!(0, buffer.index("\n") + 1).chomp }
  end

  def drain(client, buffer)
    loop do
      chunk = client.read_nonblock(65_536, exception: false)
      return if chunk == :wait_readable || chunk.nil?

      buffer << chunk
    end
  end

  def eof?(client)
    client.read_nonblock(1, exception: false).nil?
  rescue Errno::ECONNRESET
    true
  end

  def test_echo_round_trip
    start_server
    client = connect
    client.write("hello\n")

    assert_equal ['hello'], read_lines(client, 1)
  end

  def test_multiple_lines_in_one_write
    start_server
    client = connect
    client.write("one\ntwo\n")

    assert_equal %w[one two], read_lines(client, 2)
  end

  def test_crlf_and_fragmented_lines
    start_server
    client = connect
    client.write('hel')
    @server.tick
    client.write("lo\r\nwor")
    @server.tick
    client.write("ld\n")

    assert_equal %w[hello world], read_lines(client, 2)
  end

  def test_nil_response_sends_nothing
    start_server { |line| line == 'quiet' ? nil : line }
    client = connect
    client.write("quiet\nloud\n")

    assert_equal ['loud'], read_lines(client, 1)
  end

  def test_oversized_line_gets_error_and_connection_closes
    start_server(max_line_bytes: 64)
    client = connect
    client.write('x' * 200)

    assert_equal ['TOO LONG'], read_lines(client, 1)
    tick_until { eof?(client) }
  end

  def test_foreign_client_is_closed_before_its_body_runs
    handled = []
    start_server { |line| handled << line && line }
    client = connect
    client.write("POST / HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n{\"method\":\"delete_entities\"}\n")

    assert_equal ['FOREIGN'], read_lines(client, 1)
    tick_until { eof?(client) }
    assert_empty handled
  end

  def test_reset_connection_is_dropped
    start_server
    client = connect
    client.setsockopt(Socket::SOL_SOCKET, Socket::SO_LINGER, [1, 0].pack('ii'))
    client.close

    tick_until { @server.connection_count.zero? }
  end

  def test_eof_connection_is_dropped
    start_server
    client = connect
    client.close

    tick_until { @server.connection_count.zero? }
  end

  def test_handler_exception_does_not_stop_server
    start_server { |line| line == 'bad' ? raise('boom') : 'ok' }
    bad = connect
    good = connect
    bad.write("bad\n")
    good.write("hi\n")

    assert_equal ['ok'], read_lines(good, 1)
    assert @server.running?
    assert_equal 1, @logger.errors.size
  end

  def test_large_response_is_fully_delivered
    payload = 'a' * 5_000_000
    start_server { payload }
    client = connect
    client.write("big\n")

    assert_equal payload.bytesize, read_lines(client, 1).first.bytesize
  end

  def test_binds_only_to_localhost
    start_server

    assert_equal '127.0.0.1', @server.local_address.ip_address
  end

  def test_start_on_busy_port_raises
    start_server
    other = Transport::Server.new(handler: FakeHandler.new, logger: @logger, port: @server.port)

    assert_raises(Errno::EADDRINUSE) { other.start }
  end

  def test_stop_closes_clients
    start_server
    client = connect
    @server.stop

    assert_equal 0, @server.connection_count
    refute @server.running?
    tick_until { eof?(client) }
  end

  def test_tick_is_ignored_when_stopped
    server = Transport::Server.new(handler: FakeHandler.new, logger: @logger, port: 0)

    server.tick
    refute server.running?
  end
end
