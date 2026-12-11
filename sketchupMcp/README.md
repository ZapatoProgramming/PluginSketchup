# SketchUp Agent Bridge: servidor MCP

Servidor MCP que deja a un agente de IA (hoy Claude) trabajar en el modelo de SketchUp que tienes
abierto: dibujar, empujar/tirar, mover, agrupar, pintar, organizar etiquetas
y escenas, mover la cámara y **tomar capturas para ver** lo que hizo.

Funciona junto con la extensión **Agent Bridge** de SketchUp
(`../sketchupExtension`). Todo ocurre en tu computadora: la conexión entre
el agente y SketchUp no sale a la red.

## Instalación (Claude Desktop)

Los pasos para usuarios, sin programar, están en el [README principal](../README.md#cómo-instalar).
El zip con todo lo que se instala se arma con `../release.sh`.

No hace falta instalar Node ni tocar archivos de configuración: Claude Desktop
ya trae lo necesario.

### Si algo no funciona

- **Claude dice que SketchUp no está disponible:** abre SketchUp. El servidor
  de la extensión arranca solo; si alguien lo apagó, enciéndelo en
  Extensiones → Agent Bridge → Iniciar servidor.
- **Cambiaste el puerto en SketchUp:** pon el mismo en Claude Desktop →
  Configuración → Extensiones → SketchUp → *Puerto de SketchUp*.

## Claude Code

Instala el plugin, que trae el servidor y las dos skills:

```bash
claude plugin marketplace add /ruta/a/PluginSketchup
claude plugin install sketchup@sketchup-agent-bridge
```

El plugin vive en `../plugins/claude-code` y ya incluye el servidor
compilado, así que no hace falta compilar nada para instalarlo.

## Configuración

| Variable | Por defecto | Para qué |
|---|---|---|
| `SKETCHUP_PORT` | `9876` | Puerto de la extensión en SketchUp |
| `SKETCHUP_TIMEOUT_MS` | `60000` | Tiempo máximo de espera por respuesta |

En Claude Desktop el puerto se cambia desde la configuración de la extensión.

## Desarrollo

```bash
npm install
npm run catalog     # reexporta los comandos de la extensión a src/catalog.json (requiere Ruby)
npm run typecheck   # TypeScript sin errores
npm run build       # build/server/index.js (un solo archivo, con dependencias) y su copia en el plugin
npm run pack        # build + dist/sketchup.mcpb + un .skill por cada skill del plugin
```

`npm run build` copia el servidor a
`../plugins/claude-code/server/sketchup-mcp.mjs` y le pone al plugin la
versión de `package.json`. Esa copia se sube al repositorio, para que el
plugin se instale sin compilar.

Las instrucciones que Claude lee al conectarse están en `src/server.ts`
(`INSTRUCTIONS`): primero cuándo usar SketchUp y luego cómo. Las skills están
en `../plugins/claude-code/skills/`; su `description` es el segundo
disparador, así que si cambias lo que hace el servidor, revisa las tres cosas.

Las herramientas **no se escriben a mano**: salen de `src/catalog.json`, que
se genera desde las declaraciones `desc`/`param` de la extensión. Si agregas
o cambias un comando en la extensión, corre `npm run catalog` y vuelve a
empaquetar.

### Estructura

```
src/
  index.ts           arranque: configuración, verificación del catálogo, stdio
  server.ts          una herramienta MCP por comando + instrucciones para Claude
  schema.ts          parámetros del catálogo → esquemas (lo que Claude ve)
  bridge-client.ts   cliente JSON-RPC por TCP hacia SketchUp (reconecta solo)
  results.ts         respuestas y errores → resultados MCP (capturas como imagen)
  catalog.json       generado desde la extensión
manifest.base.json   manifiesto del paquete .mcpb (versión y herramientas se completan al empaquetar)
scripts/             build (esbuild + copia al plugin) y pack (mcpb + .skill)

../.claude-plugin/marketplace.json     marketplace local de Claude Code
../plugins/claude-code/
  .claude-plugin/plugin.json           manifiesto del plugin (versión sincronizada por build)
  .mcp.json                            arranca server/sketchup-mcp.mjs
  server/sketchup-mcp.mjs              generado por npm run build
  skills/sketchup-modeling/SKILL.md    cuándo y cómo modelar en SketchUp
  skills/design-partner/               plan de diseño y criterio de arquitecto (con references/)
```
