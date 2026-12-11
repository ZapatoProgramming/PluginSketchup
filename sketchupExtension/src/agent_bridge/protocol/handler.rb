# frozen_string_literal: true

require_relative 'json_rpc'

module AgentBridge
  module Protocol
    # Turns one incoming line into one outgoing line (or nil).
    #
    # It is the only place that knows both the wire format and the
    # dispatcher, and it guarantees that no exception escapes: every failure
    # becomes a JSON-RPC error response.
    class Handler
      BACKTRACE_LINES = 10

      # @param dispatcher [#call(method_name, params)] returns the result
      def initialize(dispatcher, logger:)
        @dispatcher = dispatcher
        @logger = logger
      end

      # @return [String, nil] the response line, or nil for notifications
      def call(line)
        request = JsonRpc.parse(line)
        respond(request) { dispatch(request) }
      rescue Error => e
        JsonRpc.failure(nil, e)
      end

      def oversized_line_response
        JsonRpc.failure(nil, InvalidRequest.new('Line too long'))
      end

      # Every JSON-RPC request is a JSON object, so its line starts with "{".
      # Anything else is not one of our clients: above all an HTTP request
      # that a web page sent to this port, whose JSON body must never run.
      # The server answers foreign_line_response and closes the connection
      # without reading further lines.
      def accepts?(line)
        line.b.match?(/\A[ \t]*\{/n)
      end

      def foreign_line_response
        JsonRpc.failure(nil, InvalidRequest.new('not a JSON-RPC request; closing the connection'))
      end

      private

      def dispatch(request)
        raise InvalidParams, 'params must be an object' unless request.params.is_a?(Hash)

        @dispatcher.call(request.method_name, request.params)
      end

      def respond(request)
        result = yield
        request.notification? ? nil : JsonRpc.success(request.id, result)
      rescue Error => e
        reply_error(request, e)
      rescue StandardError => e
        log_crash(request, e)
        reply_error(request, InternalError.new(e.message))
      end

      def reply_error(request, error)
        request.notification? ? nil : JsonRpc.failure(request.id, error)
      end

      def log_crash(request, error)
        trace = Array(error.backtrace).first(BACKTRACE_LINES).join("\n  ")
        @logger.error("#{request.method_name} raised #{error.class}: #{error.message}\n  #{trace}")
      end
    end
  end
end
