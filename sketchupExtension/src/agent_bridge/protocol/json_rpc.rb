# frozen_string_literal: true

require 'json'
require_relative 'errors'

module AgentBridge
  module Protocol
    # A parsed JSON-RPC request. `notification` is true when the client sent
    # no "id" and therefore expects no response.
    Request = Struct.new(:id, :method_name, :params, :notification) do
      def notification?
        notification ? true : false
      end
    end

    # Parsing and serialization of JSON-RPC 2.0 messages (one per line).
    module JsonRpc
      VERSION = '2.0'

      module_function

      # @return [Request]
      # @raise [ParseError, InvalidRequest]
      def parse(line)
        payload = decode(line)
        raise InvalidRequest, 'request must be a JSON object' unless payload.is_a?(Hash)
        raise InvalidRequest, 'jsonrpc must be "2.0"' unless payload['jsonrpc'] == VERSION

        method_name = payload['method']
        unless method_name.is_a?(String) && !method_name.empty?
          raise InvalidRequest, 'method must be a non-empty string'
        end

        id = payload['id']
        unless id.nil? || id.is_a?(String) || id.is_a?(Integer)
          raise InvalidRequest, 'id must be a string, an integer or null'
        end

        params = payload.key?('params') ? payload['params'] : {}
        Request.new(id, method_name, params.nil? ? {} : params, !payload.key?('id'))
      end

      def success(id, result)
        JSON.generate('jsonrpc' => VERSION, 'id' => id, 'result' => result)
      end

      def failure(id, error)
        body = { 'code' => error.code, 'message' => error.message }
        body['data'] = error.data unless error.data.nil?
        JSON.generate('jsonrpc' => VERSION, 'id' => id, 'error' => body)
      end

      def decode(line)
        text = line.dup.force_encoding(Encoding::UTF_8)
        raise ParseError, 'request is not valid UTF-8' unless text.valid_encoding?

        JSON.parse(text)
      rescue JSON::ParserError
        raise ParseError
      end
    end
  end
end
