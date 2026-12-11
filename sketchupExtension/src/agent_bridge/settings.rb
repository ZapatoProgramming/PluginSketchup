# frozen_string_literal: true

require_relative 'support/units'
require_relative 'transport/server'

module AgentBridge
  # User preferences, persisted by SketchUp between sessions.
  module Settings
    SECTION = 'AgentBridge'
    DEFAULT_UNITS = 'm'
    PORT_RANGE = (1024..65_535).freeze

    module_function

    def port
      value = read('port', Transport::Server::DEFAULT_PORT)
      value.is_a?(Integer) && PORT_RANGE.cover?(value) ? value : Transport::Server::DEFAULT_PORT
    end

    def port=(value)
      write('port', Integer(value))
    end

    # Length unit used by the protocol for plain numbers.
    def units
      value = read('units', DEFAULT_UNITS)
      Support::Units.names.include?(value) ? value : DEFAULT_UNITS
    end

    def units=(value)
      write('units', value.to_s)
    end

    # On unless the user turned it off: many users don't know there is a server.
    def autostart?
      read('autostart', true) == true
    end

    def autostart=(value)
      write('autostart', value ? true : false)
    end

    def read(key, default)
      Sketchup.read_default(SECTION, key, default)
    end

    def write(key, value)
      Sketchup.write_default(SECTION, key, value)
    end
  end
end
