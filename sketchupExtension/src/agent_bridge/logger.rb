# frozen_string_literal: true

module AgentBridge
  # Writes prefixed lines to the SketchUp Ruby Console (or any IO).
  class Logger
    PREFIX = '[AgentBridge] '

    # @param io [#puts, nil] nil writes to $stdout through Kernel#puts, which
    #   also reaches SketchUp 2027's console, whose own #puts is private.
    def initialize(io = nil)
      @io = io
    end

    def info(message)
      write(message)
    end

    def error(message)
      write("ERROR: #{message}")
    end

    private

    def write(message)
      line = "#{PREFIX}#{message}"
      @io ? @io.puts(line) : puts(line)
    end
  end
end
