# frozen_string_literal: true

# Exports the command catalog (names, descriptions, parameters) to JSON so
# the MCP server can offer its tools without SketchUp running.
#
#   ruby tools/export_catalog.rb [output.json]     # stdout when omitted
#
# Command files only touch the SketchUp API inside method bodies, so they
# load fine in plain Ruby.

require 'fileutils'
require 'json'

src = File.expand_path('../src', __dir__)
$LOAD_PATH.unshift(src)

require 'agent_bridge/version'
require 'agent_bridge/dispatch/registry'
Dir[File.join(src, 'agent_bridge', 'commands', '*.rb')].sort.each { |file| require file }

groups = AgentBridge::Commands.constants
                              .map { |name| AgentBridge::Commands.const_get(name) }
                              .select { |value| value.is_a?(Class) && value < AgentBridge::Commands::Base }
registry = groups.each_with_object(AgentBridge::Dispatch::Registry.new) { |group, reg| reg.register(group) }

catalog = {
  extension_version: AgentBridge::VERSION,
  commands: registry.schemas.sort_by { |schema| schema[:name] }
}
json = JSON.pretty_generate(catalog)

if ARGV[0]
  FileUtils.mkdir_p(File.dirname(ARGV[0]))
  File.write(ARGV[0], "#{json}\n")
  warn "#{registry.names.size} commands -> #{ARGV[0]}"
else
  puts json
end
