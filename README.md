# SketchUp Agent Bridge

Conecta SketchUp con agentes de IA. El agente trabaja en el modelo que tienes
abierto: dibuja, levanta muros, propone ampliaciones y toma capturas para
revisar lo que hizo. Todo pasa en tu computadora.

Funciona con Claude (la aplicación de escritorio y Claude Code) y con
OpenCode (la aplicación de escritorio y la terminal).

<!-- instalar:inicio -->
## Cómo instalar en Claude

### Qué necesitas

- Una computadora Mac o Windows.
- SketchUp 2026 o más nuevo, la aplicación de escritorio. La versión web no
  acepta extensiones.
- La aplicación de escritorio de Claude, con tu cuenta iniciada. Se descarga
  en claude.ai/download.
- El zip de SketchUp Agent Bridge (por ejemplo SketchUp-Agent-Bridge-0.9.0.zip).
  Descomprímelo con doble clic: verás tres carpetas numeradas, una por paso.

### Paso 1. SketchUp

1. Abre SketchUp.
2. Ve al menú Extensiones → Extension Manager (Administrador de extensiones).
3. Haz clic en Install Extension (Instalar extensión) y elige el archivo
   agent_bridge.rbz de la carpeta "1 - SketchUp".
4. Si SketchUp avisa que la extensión no está firmada o pregunta si confías
   en ella, acepta.
5. Cierra SketchUp por completo y vuelve a abrirlo. En Mac ciérralo con
   Cmd+Q: cerrar la ventana no basta.

Para comprobarlo: en el menú Extensiones ahora aparece Agent Bridge.

### Paso 2. Claude

1. Haz doble clic en sketchup.mcpb, de la carpeta "2 - Claude". Se abre
   Claude.
2. Haz clic en Instalar.

Si el doble clic no abre Claude, abre Claude, ve a Configuración →
Extensiones y arrastra ahí el archivo.

### Paso 3. Las skills

Las skills le enseñan a Claude a modelar con orden y a proponer como
arquitecto.

1. En Claude, ve a Configuración → Capacidades.
2. En la sección Skills, sube uno por uno los dos archivos de la carpeta
   "3 - Skills": sketchup-modeling.skill y design-partner.skill.

Si no ves la sección Skills, activa primero "Ejecución de código y creación
de archivos" en esa misma página.

### Pruébalo

1. Abre SketchUp con un modelo.
2. En Claude, empieza una conversación nueva y escribe: ¿Qué hay en mi
   modelo?
3. La primera vez, Claude pide permiso para usar SketchUp: elige Permitir.

Ideas para pedirle:

- "Dibuja una caja de 4 × 3 m y 2.7 m de alto, y muéstrame cómo quedó."
- "Levanta muros de 15 cm sobre esta planta."
- "Tienes libertad: propón una ampliación para este edificio." Primero te
  presenta un plan con opciones y solo modela la que elijas.

Claude funciona en la aplicación de escritorio, en la misma computadora donde
está SketchUp. Desde la web o el celular no puede ver tu modelo. Cada cambio
que hace es un paso de deshacer en SketchUp (Edición → Deshacer).

### Si algo no funciona

- Claude dice que SketchUp no está disponible: abre SketchUp. Si ya estaba
  abierto, ve a Extensiones → Agent Bridge → Iniciar servidor.
- No aparece Agent Bridge en el menú Extensiones: instala otra vez
  agent_bridge.rbz y cierra SketchUp por completo antes de reabrirlo.
- Claude no usa SketchUp: revisa en Configuración → Extensiones que SketchUp
  esté activado, y empieza una conversación nueva.

### Actualizar a una versión nueva

Repite los tres pasos con los archivos del zip nuevo. La extensión y el
conector se reemplazan solos; recuerda cerrar SketchUp por completo después
del paso 1. Si Claude no te deja subir una skill porque ya existe, borra la
anterior y súbela otra vez.
<!-- instalar:fin -->

<!-- instalar-opencode:inicio -->
## Cómo instalar en OpenCode

### Qué necesitas

- Una computadora Mac o Windows.
- SketchUp 2026 o más nuevo, la aplicación de escritorio. La versión web no
  acepta extensiones.
- OpenCode, la aplicación de escritorio (se descarga en opencode.ai/download),
  con un modelo de IA ya elegido. Usa un modelo que vea imágenes (por ejemplo
  Claude, GPT o Gemini): el agente revisa su trabajo con capturas del modelo.
- Node.js, la versión LTS. Se descarga en nodejs.org; instálalo como cualquier
  programa. Lo usa el conector de SketchUp.
- El zip de SketchUp Agent Bridge para OpenCode (por ejemplo
  SketchUp-Agent-Bridge-OpenCode-0.9.0.zip). Descomprímelo con doble clic:
  verás dos carpetas numeradas, una por paso.

### Paso 1. SketchUp

1. Abre SketchUp.
2. Ve al menú Extensiones → Extension Manager (Administrador de extensiones).
3. Haz clic en Install Extension (Instalar extensión) y elige el archivo
   agent_bridge.rbz de la carpeta "1 - SketchUp".
4. Si SketchUp avisa que la extensión no está firmada o pregunta si confías
   en ella, acepta.
5. Cierra SketchUp por completo y vuelve a abrirlo. En Mac ciérralo con
   Cmd+Q: cerrar la ventana no basta.

Para comprobarlo: en el menú Extensiones ahora aparece Agent Bridge.

### Paso 2. OpenCode

1. Cierra OpenCode si está abierto (en Mac, con Cmd+Q).
2. Abre la carpeta "2 - OpenCode" y haz doble clic en el instalador de tu
   computadora: "Instalar en Mac.command" o "Instalar en Windows.cmd".
3. Se abre una ventana que instala el conector de SketchUp y las dos skills
   (sketchup-modeling y design-partner) y avisa cuando termina. Ciérrala.

Si el instalador no abre:

- Mac, aviso de que no se puede comprobar el archivo: haz clic en Aceptar, ve
  a Ajustes del Sistema → Privacidad y seguridad y, abajo, haz clic en "Abrir
  igualmente" (o "Abrir de todos modos"). Vuelve a hacer doble clic en el
  instalador y, si pregunta, elige Abrir.
- Windows, aviso "Windows protegió su PC": haz clic en "Más información" y
  luego en "Ejecutar de todas formas".
- La ventana dice que falta Node.js: instálalo desde nodejs.org y vuelve a
  hacer doble clic en el instalador.

### Pruébalo

1. Abre SketchUp con un modelo.
2. Abre OpenCode y abre una carpeta, por ejemplo la del modelo, y empieza una
   sesión nueva.
3. Escribe: ¿Qué hay en mi modelo?

Ideas para pedirle:

- "Dibuja una caja de 4 × 3 m y 2.7 m de alto, y muéstrame cómo quedó."
- "Levanta muros de 15 cm sobre esta planta."
- "Tienes libertad: propón una ampliación para este edificio." Primero te
  presenta un plan con opciones y solo modela la que elijas.

OpenCode tiene que estar en la misma computadora que SketchUp. Cada cambio que
hace el agente es un paso de deshacer en SketchUp (Edición → Deshacer). Las
capturas que guarda quedan como archivos .png; el agente te dice dónde.

### Si algo no funciona

- El agente dice que SketchUp no está disponible: abre SketchUp. Si ya estaba
  abierto, ve a Extensiones → Agent Bridge → Iniciar servidor.
- No aparece Agent Bridge en el menú Extensiones: instala otra vez
  agent_bridge.rbz y cierra SketchUp por completo antes de reabrirlo.
- El agente no usa SketchUp: cierra OpenCode por completo, vuelve a abrirlo y
  empieza una sesión nueva. Si sigue igual, vuelve a hacer doble clic en el
  instalador y lee lo que dice la ventana.
- El agente no ve las capturas: el modelo de IA que elegiste no acepta
  imágenes. Cambia a uno que sí.

### Actualizar a una versión nueva

Repite los dos pasos con los archivos del zip nuevo. La extensión, el conector
y las skills se reemplazan solos; recuerda cerrar SketchUp por completo después
del paso 1 y OpenCode antes del paso 2.
<!-- instalar-opencode:fin -->

## Para desarrolladores

| Carpeta | Qué es |
|---|---|
| [`sketchupExtension/`](sketchupExtension/README.md) | Extensión de SketchUp (Ruby): el servidor local que ejecuta los comandos en el modelo |
| [`sketchupMcp/`](sketchupMcp/README.md) | Servidor MCP (TypeScript) que convierte esos comandos en herramientas de Claude |
| `plugins/claude-code/` | Plugin de Claude Code: el servidor compilado y las skills `sketchup-modeling` y `design-partner` |
| `plugins/opencode/` | Instalador para OpenCode: copia ese mismo servidor y esas skills a la configuración de OpenCode |

### Armar los zips para instalar

```bash
./release.sh
```

Crea dos zips en `dist/`, cada uno con la extensión y su guía de instalación de
arriba (como `LEEME.txt`):

- `SketchUp-Agent-Bridge-<versión>.zip`, para Claude: el conector `.mcpb` y las
  dos skills `.skill`.
- `SketchUp-Agent-Bridge-OpenCode-<versión>.zip`, para OpenCode: los
  instaladores de doble clic, el servidor y las dos skills.

La versión sale de `sketchupMcp/package.json`. Necesita Ruby, Node y
`npm install` hecho en `sketchupMcp/`.

Para publicarlo como release de GitHub, cuando el repositorio tenga remoto:

```bash
gh release create v<versión> dist/SketchUp-Agent-Bridge-<versión>.zip
```

### Claude Code

```bash
claude plugin marketplace add /ruta/a/PluginSketchup
claude plugin install sketchup@sketchup-agent-bridge
```

### OpenCode

```bash
node plugins/opencode/archivos/instalar.mjs
```

Copia `plugins/claude-code/server/sketchup-mcp.mjs` a
`~/.config/opencode/sketchup-agent-bridge/`, las skills a
`~/.config/opencode/skills/` y agrega el servidor `sketchup` en
`mcp.servers` del `opencode.json(c)` global, con la ruta completa de Node y
`codemode: false` (así `capture_view` le llega al modelo como imagen). Si ya
había un archivo de configuración, deja una copia `.bak` antes de reescribirlo.
Respeta `XDG_CONFIG_HOME`. Para otro puerto de SketchUp, agrega
`"environment": { "SKETCHUP_PORT": "<puerto>" }` a esa entrada.
