#!/usr/bin/env bash
# Arma dist/SketchUp-Agent-Bridge-<versión>.zip con todo lo que se instala: la
# extensión de SketchUp, el conector de Claude, las skills y la guía de
# instalación del README (como LEEME.txt). La versión sale de
# sketchupMcp/package.json.
set -euo pipefail

root="$(cd "$(dirname "$0")" && pwd)"
version="$(node -p "require('$root/sketchupMcp/package.json').version")"
name="SketchUp-Agent-Bridge-$version"
output="$root/dist/$name.zip"

bash "$root/sketchupExtension/build_rbz.sh"
(cd "$root/sketchupMcp" && npm run --silent pack)

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
stage="$work/$name"
mkdir -p "$stage/1 - SketchUp" "$stage/2 - Claude" "$stage/3 - Skills"
cp "$root/sketchupExtension/dist/agent_bridge.rbz" "$stage/1 - SketchUp/"
cp "$root/sketchupMcp/dist/sketchup.mcpb" "$stage/2 - Claude/"
cp "$root"/sketchupMcp/dist/*.skill "$stage/3 - Skills/"

# La guía es la sección del README entre las marcas instalar:inicio/fin.
{
  echo "SketchUp Agent Bridge $version"
  echo
  sed -n '/<!-- instalar:inicio -->/,/<!-- instalar:fin -->/p' "$root/README.md" | sed '1d;$d'
} > "$stage/LEEME.txt"

mkdir -p "$root/dist"
rm -f "$output"
(cd "$work" && zip -q -r -X "$output" "$name" -x '*.DS_Store')
echo "Creado: $output"
