# frozen_string_literal: true

# Loader: the only file SketchUp reads at startup. It registers the
# extension; the code in agent_bridge/ loads only when the extension is
# enabled in the Extension Manager.

require 'sketchup.rb'
require 'extensions.rb'
require_relative 'agent_bridge/version'

module AgentBridge
  unless file_loaded?(__FILE__)
    extension = SketchupExtension.new('Agent Bridge', File.join(__dir__, 'agent_bridge', 'main'))
    extension.description = 'Servidor TCP local (JSON-RPC) para que un agente lea y modifique el modelo.'
    extension.version = VERSION
    extension.creator = 'Agent Bridge'
    Sketchup.register_extension(extension, true)
    file_loaded(__FILE__)
  end
end
