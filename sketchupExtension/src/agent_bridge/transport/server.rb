# frozen_string_literal: true

require 'socket'
require_relative 'connection'

module AgentBridge
  module Transport
    # TCP server driven by an external clock: call #tick periodically (SketchUp
    # does it from UI.start_timer on the main thread). Nothing here blocks and
    # nothing here knows about SketchUp; lines go to `handler` and its
    # answers go back to the same client.
    class Server
      HOST = '127.0.0.1'
      DEFAULT_PORT = 9876

      # @param handler [#call(line) -> String|nil, #accepts?(line),
      #   #oversized_line_response, #foreign_line_response]
      def initialize(handler:, logger:, port: DEFAULT_PORT,
                     max_line_bytes: Connection::DEFAULT_MAX_LINE_BYTES)
        @handler = handler
        @logger = logger
        @port = port
        @max_line_bytes = max_line_bytes
        @listener = nil
        @connections = []
        @ticking = false
      end

      # @raise [SystemCallError] e.g. Errno::EADDRINUSE when the port is taken
      def start
        return if running?

        @listener = TCPServer.new(HOST, @port)
      end

      def stop
        @connections.each(&:close)
        @connections.clear
        @listener.close if @listener && !@listener.closed?
        @listener = nil
      end

      def running?
        !@listener.nil?
      end

      # The bound port (useful when started with port 0).
      def port
        running? ? local_address.ip_port : @port
      end

      def local_address
        @listener.local_address
      end

      def connection_count
        @connections.size
      end

      # One pass: accept new clients, answer complete lines, write output.
      # Re-entrant calls (a timer firing while a command is still running)
      # are ignored.
      def tick
        return if @ticking || !running?

        @ticking = true
        begin
          accept_clients
          @connections.each { |connection| service(connection) }
          @connections.reject!(&:closed?)
        ensure
          @ticking = false
        end
      end

      private

      def accept_clients
        loop do
          socket = @listener.accept_nonblock(exception: false)
          return if socket == :wait_readable

          socket.setsockopt(Socket::IPPROTO_TCP, Socket::TCP_NODELAY, 1)
          @connections << Connection.new(socket, max_line_bytes: @max_line_bytes)
        end
      rescue IOError, SystemCallError => e
        @logger.error("accept failed: #{e.class}: #{e.message}")
      end

      def service(connection)
        connection.read_lines.each do |line|
          unless @handler.accepts?(line)
            reject(connection)
            break
          end

          response = @handler.call(line)
          connection.send_line(response) if response
        end
      rescue LineTooLong
        connection.send_line(@handler.oversized_line_response)
        connection.close_after_flush!
      rescue StandardError => e
        @logger.error("connection dropped: #{e.class}: #{e.message}")
        connection.close
      ensure
        connection.flush unless connection.closed?
      end

      # A client that does not speak the protocol (a browser, a port scanner)
      # gets one error line and is disconnected; the rest of what it sent is
      # never handled.
      def reject(connection)
        connection.send_line(@handler.foreign_line_response)
        connection.close_after_flush!
        @logger.info('closed a connection that does not speak JSON-RPC (a web page or another program?)')
      end
    end
  end
end
