# Agent Bridge para SketchUp

Extensión para SketchUp 2026 que abre un servidor TCP local con el que un
agente (por ejemplo, a través de un MCP) puede leer y modificar el modelo
abierto: dibujar, empujar/tirar, mover, agrupar, pintar, mover la cámara y
capturar imágenes para "ver" el resultado.

- Escucha solo en `127.0.0.1` (puerto `9876` por defecto). No acepta
  conexiones desde la red.
- Habla JSON-RPC 2.0, un mensaje por línea.
- Cada comando que modifica el modelo es **un solo paso de deshacer**. Si
  falla a mitad, se revierte entero.
- Para usarlo con Claude, instala también el MCP de `../sketchupMcp`
  (paquete `.mcpb` para Claude Desktop).

## Instalación

Para instalarla como usuario, sigue el [README principal](../README.md#cómo-instalar).

### Con un `.rbz`

```bash
./build_rbz.sh        # crea dist/agent_bridge.rbz
```

En SketchUp: **Extensiones → Extension Manager → Install Extension** y elige
`dist/agent_bridge.rbz`.

### Para desarrollo (sin empaquetar)

Crea un archivo `agent_bridge_dev.rb` en la carpeta Plugins de SketchUp con:

```ruby
load 'C:/ruta/a/sketchupExtension/src/agent_bridge.rb'
```

La carpeta Plugins está en
`%AppData%\SketchUp\SketchUp 2026\SketchUp\Plugins` (Windows) o en
`~/Library/Application Support/SketchUp 2026/SketchUp/Plugins` (macOS).

## Uso

El servidor **arranca solo** al abrir SketchUp. Para que no lo haga,
desmarca **Iniciar automáticamente** en el menú **Extensiones → Agent Bridge**:

| Opción | Qué hace |
|---|---|
| Iniciar servidor / Detener servidor | Abre o cierra el puerto |
| Puerto… | Cambia el puerto (reinicia el servidor si está activo) |
| Unidades… | Unidad de los números sin unidad: `mm`, `cm`, `m`, `in`, `ft` |
| Iniciar automáticamente | Arranca el servidor al abrir SketchUp (activado por defecto) |
| Estado | Puerto, conexiones y unidad actual |

Los mensajes de la extensión salen en **Ventana → Consola Ruby** con el
prefijo `[AgentBridge]`.

## Protocolo

Un objeto JSON-RPC 2.0 por línea, terminado en `\n`:

```json
{"jsonrpc":"2.0","id":1,"method":"create_box","params":{"origin":[0,0,0],"width":4,"depth":"350cm","height":"2700mm"}}
```

Respuesta correcta:

```json
{"jsonrpc":"2.0","id":1,"result":{"group":{"id":4127,"type":"group", ...}}}
```

Respuesta con error:

```json
{"jsonrpc":"2.0","id":2,"error":{"code":-32001,"message":"Entity not found: 999","data":{"ids":[999]}}}
```

| Código | Significado |
|---|---|
| -32700 | JSON inválido |
| -32600 | Pedido JSON-RPC inválido (o línea de más de 1 MB) |
| -32601 | Comando inexistente |
| -32602 | Parámetro faltante, sobrante o con tipo incorrecto |
| -32603 | Error inesperado (el detalle queda en la Consola Ruby) |
| -32000 | No hay modelo abierto |
| -32001 | Entidad, etiqueta, material, escena o componente inexistente |
| -32002 | La operación necesita SketchUp Pro |
| -32003 | SketchUp no pudo hacer la operación (no es sólido, offset demasiado grande…) |

### Convenciones

- **Longitudes**: los números van en la unidad configurada (metros por
  defecto). También se acepta texto con unidad en cualquier medida: `"250mm"`,
  `"25cm"`, `"2,5m"`, `"10'"`, `"6\""`. Las respuestas vienen en la unidad
  configurada (áreas en esa unidad al cuadrado).
- **Ángulos** en grados. **Puntos y vectores** como `[x, y, z]`.
- **Colores** como `"#RRGGBB"`, `[r, g, b]` o un nombre (`"red"`).
- **Entidades** por `id` (el `persistent_id` de SketchUp, estable al guardar y
  reabrir). Etiquetas, materiales, escenas y componentes por nombre.
- Las caras nuevas miran hacia `normal` (por defecto hacia arriba), así que un
  `push_pull` positivo extruye hacia donde se espera.
- **Coordenadas del modelo** en todo el protocolo, también para entidades
  dentro de grupos: puntos, vectores y `bounds` se convierten desde y hacia los
  ejes propios de cada grupo. Si la entidad está dentro de un componente con
  varias copias, la posición es ambigua: la respuesta trae
  `coordinates: "local"` y `move/rotate/scale_entities` piden `local: true`.
- **`material: null`** en `apply_material` quita el material (vuelve a
  *Default*); omitir `material` sigue siendo un error.
- Las operaciones de sólidos devuelven un grupo **nuevo** (id nuevo) que
  conserva nombre, etiqueta y material del objetivo; `replaced_ids` lista los
  ids que ya no existen.
- `create_component` pone el punto de inserción en la esquina mínima, y
  `place_component` gira alrededor de ese punto, no del centro.
- Una escena guarda la visibilidad de etiquetas del momento en que se crea;
  `list_scenes` y `create_scene` devuelven `hidden_tags`, y `update_scene` la
  corrige sin borrar la escena.
- `copy_entities` acepta piezas que están dentro de otro grupo (un muro dentro
  de un ala) y deja las copias en el contexto activo. Con `mirror`, la copia de
  un grupo lleva el espejo dentro de su geometría y sus caras hacia afuera;
  `faces_reversed` dice cuántas se voltearon.
- `check_clashes` separa `crossing` (comparten volumen; con Pro, volumen exacto
  aunque estén en grupos distintos), `touching` (se tocan) y `box_overlap_only`
  (las cajas se cruzan pero los sólidos no, como en un grupo en L).
- `capture_view` acepta `show_tags` / `hide_tags` solo para esa captura.
- Propuestas: las herramientas que crean grupos, componentes, etiquetas y
  escenas aceptan `proposal` y lo guardan como atributo (`agent_bridge` →
  `proposal`). `list_proposals` las muestra con su visibilidad y
  `purge_proposal` borra una entera (piezas, etiquetas y escenas) en un paso.
- `copy_entities` y `array_copies` aceptan `tag`, que pone la copia y todo lo
  que contiene en esa etiqueta; las copias nunca heredan la propuesta del
  original.
- `find_adjacent` lista lo que toca o se cruza con un grupo (con `deep` también
  dentro de otros grupos) y `check_orphans` encuentra piezas aisladas,
  flotando o bajo el terreno.
- `copy_entities` duplica grupos o componentes con mover, girar, escalar o
  reflejar; las copias de grupos tienen su propia definición.
- `load_component` carga un `.skp` local (por ejemplo descargado de 3D
  Warehouse). La extensión no descarga de 3D Warehouse por sí misma:
  `load_from_url` bloquea SketchUp mientras descarga y esas descargas piden
  iniciar sesión.

### Comandos

La lista completa, con parámetros y tipos, la devuelve `list_commands`. Para
exportarla sin SketchUp (la usa el MCP): `ruby tools/export_catalog.rb salida.json`.

| Área | Comandos |
|---|---|
| Sistema | `ping`, `list_commands`, `undo` |
| Lectura | `get_model_info`, `get_selection`, `set_selection`, `find_entities`, `get_entity`, `list_tags`, `list_materials`, `list_components`, `list_scenes`, `get_camera` |
| Creación | `create_line`, `create_face`, `create_rectangle`, `create_circle`, `create_arc`, `create_polygon`, `create_box`, `create_extrusion`, `create_slab` |
| Modificación | `push_pull` (con `as_group`), `follow_me`, `offset_face`, `move_entities`, `rotate_entities`, `scale_entities`, `delete_entities`, `intersect_faces` |
| Sólidos | `solid_union`, `solid_subtract`, `solid_intersect`, `solid_trim`, `solid_split` (Pro), `outer_shell`, `check_clashes`, `find_adjacent`, `check_orphans` |
| Organización | `create_group`, `create_component`, `place_component`, `load_component`, `copy_entities`, `array_copies`, `explode`, `create_tag`, `assign_tag`, `set_tag_visibility`, `delete_tag`, `create_material`, `apply_material`, `create_scene`, `update_scene`, `activate_scene`, `delete_scene`, `list_proposals`, `purge_proposal` |
| Vista | `set_camera`, `set_standard_view`, `zoom_extents`, `zoom_to_entities`, `capture_view` |

## Probar a mano

macOS / Linux:

```bash
echo '{"jsonrpc":"2.0","id":1,"method":"ping"}' | nc 127.0.0.1 9876
```

Windows (PowerShell):

```powershell
$client = New-Object System.Net.Sockets.TcpClient('127.0.0.1', 9876)
$stream = $client.GetStream()
$writer = New-Object System.IO.StreamWriter($stream); $writer.AutoFlush = $true
$reader = New-Object System.IO.StreamReader($stream)
$writer.WriteLine('{"jsonrpc":"2.0","id":1,"method":"ping"}')
$reader.ReadLine()
$client.Close()
```

## Pruebas

- **Unitarias** (Ruby puro, fuera de SketchUp): protocolo, servidor TCP,
  dispatcher, unidades y offset. Desde `sketchupExtension/`:

  ```bash
  ruby -Isrc -Itests/unit tests/unit/run_all.rb
  ```

- **Dentro de SketchUp** (comandos): instala
  [TestUp 2](https://github.com/SketchUp/testup-2), agrega la carpeta
  `tests/sketchup` como ruta de pruebas y ejecútalas desde TestUp con la
  extensión cargada. Las pruebas vacían el modelo activo: úsalas en un modelo
  nuevo.

## Estructura

```
src/agent_bridge.rb          cargador (registra la extensión)
src/agent_bridge/
  main.rb, app.rb            arranque, menú, temporizador del servidor
  transport/                 sockets no bloqueantes y framing por líneas
  protocol/                  JSON-RPC: parseo, respuestas, errores
  dispatch/                  registro de comandos, parámetros, deshacer
  support/                   unidades, búsqueda, serialización, offset
  commands/                  un archivo por área; cada método con `desc` es un comando
```

Para agregar un comando, declara `desc`, `param` y (si cambia el modelo)
`mutates` justo encima de un método en el archivo de su área:

```ruby
desc 'Push/pull a face along its normal.'
mutates
param :face_id,  :entity_id, kind: :face
param :distance, :length, nonzero: true
def push_pull(face_id:, distance:)
  # face_id ya llega como la cara; distance, en pulgadas
end
```
