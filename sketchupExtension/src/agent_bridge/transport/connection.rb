# frozen_string_literal: true

module AgentBridge
  module Transport
    # Raised when a client sends more than `max_line_bytes` without a newline.
    class LineTooLong < StandardError; end

    # One client socket. Splits incoming bytes into lines and buffers outgoing
    # data, so that reading and writing never block SketchUp's main thread.
    class Connection
      DEFAULT_MAX_LINE_BYTES = 1_048_576
      READ_CHUNK_BYTES = 65_536
      NEWLINE = "\n".b.freeze
      DISCONNECT_ERRORS = [
        IOError, Errno::ECONNRESET, Errno::ECONNABORTED, Errno::EPIPE,
        Errno::ENOTCONN, Errno::ESHUTDOWN
      ].freeze

      def initialize(io, max_line_bytes: DEFAULT_MAX_LINE_BYTES)
        @io = io
        @max_line_bytes = max_line_bytes
        @inbox = String.new(encoding: Encoding::BINARY)
        @outbox = String.new(encoding: Encoding::BINARY)
        @closing = false
        @closed = false
      end

      # Reads whatever is available (one chunk at most) and returns the
      # complete lines, without their line terminators.
      #
      # @return [Array<String>] UTF-8 lines, possibly empty
      # @raise [LineTooLong]
      def read_lines
        return [] if @closing || closed?

        read_chunk
        extract_lines
      end

      def send_line(text)
        @outbox << text.b << NEWLINE
      end

      # Writes as much pending output as the socket accepts right now.
      def flush
        until @outbox.empty? || closed?
          written = @io.write_nonblock(@outbox, exception: false)
          break if written == :wait_writable

          @outbox.slice!(0, written)
        end
        close if @closing && @outbox.empty?
      rescue *DISCONNECT_ERRORS
        close
      end

      def pending_output?
        !@outbox.empty?
      end

      # Stops reading; the socket closes once pending output is written.
      def close_after_flush!
        @closing = true
      end

      def close
        return if @closed

        @closed = true
        @io.close unless @io.closed?
      rescue IOError, SystemCallError
        nil
      end

      def closed?
        @closed
      end

      private

      def read_chunk
        chunk = @io.read_nonblock(READ_CHUNK_BYTES, exception: false)
        return if chunk == :wait_readable
        return end_of_stream if chunk.nil?

        @inbox << chunk
      rescue *DISCONNECT_ERRORS
        close
      end

      # The client finished sending. Answer what is pending, then close.
      def end_of_stream
        pending_output? ? close_after_flush! : close
      end

      def extract_lines
        lines = []
        while (index = @inbox.index(NEWLINE))
          raise LineTooLong if index > @max_line_bytes

          raw = @inbox.slice!(0, index + 1).chomp
          # Blank check on raw bytes: String#strip raises on invalid UTF-8.
          lines << raw.force_encoding(Encoding::UTF_8) unless raw.strip.empty?
        end
        raise LineTooLong if @inbox.bytesize > @max_line_bytes

        lines
      end
    end
  end
end
