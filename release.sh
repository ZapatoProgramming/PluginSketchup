#!/usr/bin/env bash
# Arma en dist/ los dos zips de instalación, cada uno con la extensión de
# SketchUp y su guía del README (como LEEME.txt):
#   SketchUp-Agent-Bridge-<versión>.zip           Claude: conector .mcpb y skills .skill
#   SketchUp-Agent-Bridge-OpenCode-<versión>.zip  OpenCode: instalador, servidor y skills
# La versión sale de sketchupMcp/package.json.
set -euo pipefail

root="$(cd "$(dirname "$0")" && pwd)"
version="$(node -p "require('$root/sketchupMcp/package.json').version")"

bash "$root/sketchupExtension/build_rbz.sh"
(cd "$root/sketchupMcp" && npm run --silent pack)

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$root/dist"

# La guía es la sección del README entre <!-- <marca>:inicio --> y <!-- <marca>:fin -->.
write_guide() {
  local marker="$1" title="$2" output="$3"
  {
    echo "$title"
    echo
    sed -n "/<!-- $marker:inicio -->/,/<!-- $marker:fin -->/p" "$root/README.md" | sed '1d;$d'
  } > "$output"
}

zip_stage() {
  local name="$1" output="$root/dist/$1.zip"
  rm -f "$output"
  (cd "$work" && zip -q -r -X "$output" "$name" -x '*.DS_Store')
  echo "Creado: $output"
}

# Claude
name="SketchUp-Agent-Bridge-$version"
stage="$work/$name"
mkdir -p "$stage/1 - SketchUp" "$stage/2 - Claude" "$stage/3 - Skills"
cp "$root/sketchupExtension/dist/agent_bridge.rbz" "$stage/1 - SketchUp/"
cp "$root/sketchupMcp/dist/sketchup.mcpb" "$stage/2 - Claude/"
cp "$root"/sketchupMcp/dist/*.skill "$stage/3 - Skills/"
write_guide instalar "SketchUp Agent Bridge $version" "$stage/LEEME.txt"
zip_stage "$name"

# OpenCode
name="SketchUp-Agent-Bridge-OpenCode-$version"
stage="$work/$name"
opencode="$stage/2 - OpenCode"
mkdir -p "$stage/1 - SketchUp" "$opencode/archivos/server"
cp "$root/sketchupExtension/dist/agent_bridge.rbz" "$stage/1 - SketchUp/"
cp "$root/plugins/opencode/Instalar en Mac.command" "$root/plugins/opencode/Instalar en Windows.cmd" "$opencode/"
chmod +x "$opencode/Instalar en Mac.command"
cp "$root/plugins/opencode/archivos/instalar.mjs" "$opencode/archivos/"
cp "$root/plugins/claude-code/server/sketchup-mcp.mjs" "$opencode/archivos/server/"
cp -R "$root/plugins/claude-code/skills" "$opencode/archivos/skills"
write_guide instalar-opencode "SketchUp Agent Bridge $version para OpenCode" "$stage/LEEME.txt"
zip_stage "$name"
