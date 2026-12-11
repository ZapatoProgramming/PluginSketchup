# frozen_string_literal: true

module AgentBridge
  module Protocol
    # Base class for every error that travels back to the client as a
    # JSON-RPC error object. Subclasses only set CODE and DEFAULT_MESSAGE.
    class Error < StandardError
      CODE = -32_603
      DEFAULT_MESSAGE = 'Internal error'

      attr_reader :data

      def initialize(message = nil, data: nil)
        super(message || self.class::DEFAULT_MESSAGE)
        @data = data
      end

      def code
        self.class::CODE
      end
    end

    # --- JSON-RPC 2.0 standard errors -------------------------------------

    class ParseError < Error
      CODE = -32_700
      DEFAULT_MESSAGE = 'Parse error'
    end

    class InvalidRequest < Error
      CODE = -32_600
      DEFAULT_MESSAGE = 'Invalid request'
    end

    class MethodNotFound < Error
      CODE = -32_601
      DEFAULT_MESSAGE = 'Method not found'
    end

    class InvalidParams < Error
      CODE = -32_602
      DEFAULT_MESSAGE = 'Invalid params'
    end

    class InternalError < Error
      CODE = -32_603
      DEFAULT_MESSAGE = 'Internal error'
    end

    # --- Application errors -------------------------------------------------

    class NoModel < Error
      CODE = -32_000
      DEFAULT_MESSAGE = 'No active model'
    end

    class EntityNotFound < Error
      CODE = -32_001
      DEFAULT_MESSAGE = 'Entity not found'
    end

    class ProRequired < Error
      CODE = -32_002
      DEFAULT_MESSAGE = 'This operation requires SketchUp Pro'
    end

    class OperationFailed < Error
      CODE = -32_003
      DEFAULT_MESSAGE = 'Operation failed'
    end
  end
end
