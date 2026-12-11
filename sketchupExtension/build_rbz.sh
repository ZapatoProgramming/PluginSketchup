#!/usr/bin/env bash
# Empaqueta la extensión en dist/agent_bridge.rbz (un .rbz es un .zip).
set -euo pipefail

root="$(cd "$(dirname "$0")" && pwd)"
output="$root/dist/agent_bridge.rbz"

mkdir -p "$root/dist"
rm -f "$output"
cd "$root/src"
zip -q -r -X "$output" agent_bridge.rb agent_bridge -x '*.DS_Store'
echo "Creado: $output"
