# frozen_string_literal: true

# Entry point once the extension is enabled. Loads the layers bottom-up and
# boots the app (menu, quit observer, optional autostart).

require 'sketchup.rb'

require_relative 'version'
require_relative 'logger'
require_relative 'settings'

require_relative 'protocol/handler'
require_relative 'transport/server'
require_relative 'dispatch/dispatcher'

require_relative 'support/units'
require_relative 'support/polygon_offset'
require_relative 'support/context'
require_relative 'support/types'

require_relative 'commands/base'
require_relative 'commands/system'
require_relative 'commands/model_info'
require_relative 'commands/selection'
require_relative 'commands/query'
require_relative 'commands/drawing'
require_relative 'commands/modeling'
require_relative 'commands/transform'
require_relative 'commands/editing'
require_relative 'commands/solids'
require_relative 'commands/grouping'
require_relative 'commands/tags'
require_relative 'commands/materials'
require_relative 'commands/scenes'
require_relative 'commands/camera'
require_relative 'commands/capture'
require_relative 'commands/relations'
require_relative 'commands/versions'

require_relative 'app'

unless file_loaded?(__FILE__)
  AgentBridge::App.boot
  file_loaded(__FILE__)
end
