#!/bin/bash
# Instala SketchUp Agent Bridge en OpenCode. Ábrelo con doble clic.
cd "$(dirname "$0")" || exit 1

node_bin="$(command -v node || true)"
for candidate in /opt/homebrew/bin/node /usr/local/bin/node; do
  if [ -z "$node_bin" ] && [ -x "$candidate" ]; then node_bin="$candidate"; fi
done

if [ -z "$node_bin" ]; then
  echo "Falta Node.js. Descarga la versión LTS de https://nodejs.org, instálala"
  echo "y vuelve a abrir este archivo."
  open "https://nodejs.org/es/download"
else
  "$node_bin" "archivos/instalar.mjs"
fi

echo
read -n 1 -s -r -p "Pulsa cualquier tecla para cerrar esta ventana."
echo
