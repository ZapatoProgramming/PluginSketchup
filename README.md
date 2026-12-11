# SketchUp Agent Bridge

Conecta SketchUp con agentes de IA. El agente trabaja en el modelo que tienes
abierto: dibuja, levanta muros, propone ampliaciones y toma capturas para
revisar lo que hizo. Todo pasa en tu computadora.

Hoy funciona con Claude (la aplicación de escritorio y Claude Code).

<!-- instalar:inicio -->
## Cómo instalar

### Qué necesitas

- Una computadora Mac o Windows.
- SketchUp 2026 o más nuevo, la aplicación de escritorio. La versión web no
  acepta extensiones.
- La aplicación de escritorio de Claude, con tu cuenta iniciada. Se descarga
  en claude.ai/download.
- El zip de SketchUp Agent Bridge (por ejemplo SketchUp-Agent-Bridge-0.8.1.zip).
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

## Para desarrolladores

| Carpeta | Qué es |
|---|---|
| [`sketchupExtension/`](sketchupExtension/README.md) | Extensión de SketchUp (Ruby): el servidor local que ejecuta los comandos en el modelo |
| [`sketchupMcp/`](sketchupMcp/README.md) | Servidor MCP (TypeScript) que convierte esos comandos en herramientas de Claude |
| `plugins/claude-code/` | Plugin de Claude Code: el servidor compilado y las skills `sketchup-modeling` y `design-partner` |

### Armar el zip para instalar

```bash
./release.sh
```

Crea `dist/SketchUp-Agent-Bridge-<versión>.zip` con la extensión, el conector, las
dos skills y la guía de instalación de arriba (como `LEEME.txt`). La versión
sale de `sketchupMcp/package.json`. Necesita Ruby, Node y `npm install` hecho
en `sketchupMcp/`.

Para publicarlo como release de GitHub, cuando el repositorio tenga remoto:

```bash
gh release create v<versión> dist/SketchUp-Agent-Bridge-<versión>.zip
```

### Claude Code

```bash
claude plugin marketplace add /ruta/a/PluginSketchup
claude plugin install sketchup@sketchup-agent-bridge
```
