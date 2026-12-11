---
name: sketchup-modeling
description: Model live in the SketchUp model the user has open, through the SketchUp tools (create_box, push_pull, capture_view…). Use whenever the user wants to draw, model, build, design, extend, change, improve, measure, organize or show something in 3D (a house, a building, an extension, walls, a roof, a floor plan, stairs, furniture, a terrain, a relief or ornament on a wall, or a mock-up) or asks about their SketchUp model, even if they don't say "SketchUp" ("dibuja una casa de 8 × 10 m", "agrega un ala al edificio", "levanta los muros y ponle techo", "graba un relieve en el muro", "mejora la volumetría", "¿qué hay en mi modelo?"). Use it instead of writing Ruby, .skp files or code that generates 3D geometry.
---

# Modeling live in SketchUp

The user has SketchUp open and watches every change appear. You work only through the SketchUp
tools, and every call that changes the model is one undo step in their file. Work like a careful
modeler on someone else's project: understand what is there, extend it in its own language, show
the masses before the details, and check every step.

Tools are named here without a prefix (`create_box`); your app may list them with the SketchUp
server's prefix (`sketchup_create_box`, `mcp__sketchup__create_box`). They are the same tools.

## 1. Look first, at the start of every turn

The user edits the model between your messages, so ids from an earlier turn may point to things
that were deleted, regrouped or replaced. At the start of each turn, not only the first:

- `ping` (first turn only): confirms SketchUp is reachable and tells you `protocol_units` (what a
  plain number means) and whether this is SketchUp Pro (every solid tool except `outer_shell`
  needs Pro).
- `get_model_info`: what the model holds now, its bounds and the active editing path. New
  geometry goes into the active context, so if the user has a group open, that is where it lands.
- Look the ids you need up again with `find_entities` (by name, tag or type; `within_id` and
  `recursive` to look inside groups) or `get_selection` when the user says "this" or "lo que
  seleccioné". Use ids from earlier turns only after checking they still exist.
- If SketchUp is not reachable, tell the user to open SketchUp and, if it still fails, to use
  Extensiones > Agent Bridge > Iniciar servidor. Retrying in a loop won't help.

## 2. Coordinates

- Every point, vector and bounds is in model coordinates, also for entities inside groups: the
  tools convert to and from each group's own axes. Axes: x (red), y (green), z (blue, up). The
  front view looks at the model from −y.
- A result with `coordinates: "local"` belongs to a component that has several copies, so its
  place in the model is ambiguous. Look inside one copy with `find_entities` and `within_id` to
  get model coordinates; to move, rotate or scale things in there, pass `local: true`.
- Pass lengths with units when the user gave them ("90cm", "2.4m"); it removes unit mistakes.

## 3. Design continuity: required before adding or transforming volumes

A new wing, pavilion, roof or facade must look like it belongs to the project. Inventing a
profile or a height of your own is the most common way to get it wrong, so before the first new
volume in an existing model, take an inventory of the model's DNA and write it in your reply as a
short table:

| Trait | How to read it |
|---|---|
| Profile of each roof | Inspect its faces, not only its bounds: `find_entities` with `within_id` and `type: "face"`, then `get_entity` on the top faces for `slope`, `normal` and vertices. Note the type (flat with parapet, mono-pitch, gable, vault, sawtooth), the slope in degrees, and eave, ridge or parapet heights. |
| Heights (alturas de enrase) | Eave, cornice and parapet heights; floor-to-floor; the overall maximum height (the max z of `get_model_info` bounds). |
| Bay depth (fondo de crujía) | Depth of the built bars, measured across them. |
| Column grid and section | Spacing in both directions and the column section, from the bounds of the column groups or components. |
| Walls | Thickness and type: massive, framed, glazed, lattice. |

Then build the new pieces from those parameters:

- Reuse geometry before redrawing it. `copy_entities` duplicates existing groups or components
  with a move, rotation, scale or mirror: copy the original roof, bay, column or facade module and
  adapt the copy, rather than drawing a new one that only resembles it. The sources may sit inside
  another group (a wall inside a wing); the copies land in the active context. A mirrored copy
  comes with its faces turned out (`faces_reversed` says how many were turned).
- Derive extensions from what exists first: copy, mirror, rotate or extend existing pieces. If the
  result is too symmetric or repetitive, vary the composition with those same pieces (turns,
  offsets, overhangs, voids), not with new kinds of elements.
- Use the same heights, bay depth, grid, column section and wall thickness. A value that has to
  differ needs a reason you state in your reply.
- Reference images the user shares bring detail (lattices, overhangs, exposed structure,
  openings), not typology. Keep the project's roof type, massing and structure unless the user
  explicitly asks to change the typology.
- When the user gives you design freedom ("tienes libertad"), that freedom is in the
  composition, never in the typology. If the `design-partner` skill is available, follow it
  then: it agrees a design plan with the architect before anything is modeled.
- Hierarchy: nothing new rises above the model's current maximum height unless the user allows
  it. If the brief seems to need it, ask first.

## 4. Work in stages

1. **Masses.** Plain volumes with the right footprint, heights and roof profile; no openings,
   lattices or other detail.
2. **Compare.** Capture the existing model and the new masses in the same standard views
   (`set_standard_view` `iso`, `top` and `front`, then `capture_view` for each), so the user can
   judge them side by side. For a before/after pair, keep the camera and capture twice:
   `hide_tags` with the new masses' tag for "antes", without it for "después". `show_tags` and
   `hide_tags` apply to that capture only; the model's tags stay as they were.
   Save comparison captures with `save_path` (for example in a `capturas` folder next to the model
   file, whose path `get_model_info` gives) and send the files to the user, or give their paths
   if you can't send files.
3. **Wait for the user's go-ahead**, then detail: openings, lattices, overhangs, structure.

At the end of each stage, report which hidden proposals are left (`list_proposals`, section 6).

Skip the stages only for small, clearly specified changes ("make this wall 20 cm thicker").

## 5. Changing what exists

When the user asks to improve, refine or detail what is there ("mejora la volumetría sin cambiar
medidas ni configuración"), keep every functional trait: roof slopes, parapets, drains and
scuppers, floor levels, wall and slab thicknesses, openings, overall dimensions and the layout of
spaces.

- Inspect before replacing anything, as in section 3. A roof face with a slope other than 0, or
  a normal that is not straight up, is a deliberate fall for drainage: rebuilding it flat breaks
  the building.
- Add rather than replace: new volumes go in their own groups next to or on top of what exists
  (`push_pull` with `as_group: true` extrudes a copy of an existing face into a new group and
  leaves the face alone).
- Hide rather than delete: when something must give way, put it on a tag such as "Anterior" with
  `create_tag` / `assign_tag` and hide that tag with `set_tag_visibility`, so the user can bring
  it back. Delete or explode the user's geometry only when they ask for it.
- Don't touch materials unless the user asked for colors or materials. If you painted something
  by mistake, `apply_material` with `material: null` returns it to Default.

## 6. Proposals and versions

Each design option is a proposal with a name ("Propuesta B"), so a discarded version can be found
and removed whole.

- Pass `proposal` to every tool that creates groups, components, tags or scenes (`create_box`,
  `create_extrusion`, `create_slab`, `push_pull` with `as_group`, `create_group`,
  `copy_entities`, `array_copies`, `place_component`, `create_tag`, `create_scene`...). It is
  stored on what they create, and solid tools keep it on their result.
- Give the proposal its own tag (`create_tag` with `proposal`) and put its pieces on it.
- Every copy goes on the current proposal's tag: `copy_entities` and `array_copies` with `tag`
  and `proposal`. Without `tag` a copy keeps the original's tag and hides along with it; `tag`
  also retags everything inside the copy.
- Replacing a proposal: in the same turn, run `find_adjacent` (with `deep: true`) on its pieces
  to find what was adjusted for it (cuts, extensions, beams resting on it), check its scenes with
  `list_proposals` or `list_scenes`, and update or hide all of it together with the proposal.
- When the user approves the new version, ask once whether to purge the hidden proposals. On a
  yes, `purge_proposal` deletes each one with its pieces, tags and scenes in one undo step; check
  `moved_to_untagged` in the result, since anything else that was on its tags is now visible.

## 7. Dimensions for new models

In an existing model, the inventory of section 3 sets the dimensions. In an empty model, pin them
down with the user; when one is missing and a sensible default exists, use it and say so in your
report. Put the origin of a new object at one of its corners.

| Thing | Default |
|---|---|
| Wall thickness | 15 cm interior, 20 cm exterior |
| Floor-to-ceiling height | 2.6 m |
| Slab or flat roof | 15 cm, with a 2 % fall toward the drains |
| Parapet | 1 m high above the roof slab |
| Door | 0.9 × 2.1 m |
| Window | 1.2 × 1.2 m, sill at 0.9 m |
| Stair | riser 17.5 cm, tread 28 cm, width 1 m |
| Table / chair seat | 75 cm / 45 cm high |

## 8. Build in groups

Loose geometry in SketchUp sticks together: edges that touch split each other's faces, and parts
can no longer be moved on their own. So every part lives in its own group or component, and the
tools below make that one call each.

- A piece like one that already exists: `copy_entities` (see section 3).
- Boxy parts (walls, slabs, beams): `create_box`, already a group whose origin is the box corner.
- Any flat outline extruded (an L-shaped wall, a prism): `create_extrusion` with the points and a
  distance. It returns a group and leaves no loose face behind.
- Floors, flat or sloped roofs and ramps: `create_slab` with the top surface's points and a
  thickness; the slab hangs below that surface, and the result reports its slope.
- A volume on an existing face, such as a parapet on a roof edge: `push_pull` with
  `as_group: true`.
- Only for shapes those don't cover: draw with `create_face` / `create_circle` /
  `create_polygon`, `push_pull`, then right away `create_group` with the face id and every id in
  push_pull's `created` list.
- Repeated items (columns, windows, modules): build or pick one, `create_component`, then
  `array_copies` for a row at an even spacing or `place_component` for each copy.
- `place_component` puts the component's insertion point at `position`. For components made with
  `create_component` that point is the min corner of its bounds, and `rotation` turns the copy
  around it, not around its center; to turn it about its center, use `copy_entities` or
  `rotate_entities` with `center` in the middle of its bounds.
- Name groups and components in the user's language ("Muro norte", "Losa azotea").
- Profiles along a path (moldings, handrails): `follow_me`. Frames and rims: `offset_face`, then
  push_pull the ring.

## 9. Trees, people and other entourage

Never model vegetation or people from primitives (a cone on a cylinder is not a tree). Use real
components, or mark the spot and ask:

- A component already in the model: `list_components`, then `place_component`.
- A .skp file on this computer: `load_component` with its full path. Check `size` against the
  real scale (a person about 1.7 m tall, a young tree 4–6 m) before placing many copies.
- From 3D Warehouse: ask the user to insert it from SketchUp's 3D Warehouse window (Window > 3D
  Warehouse) and then place copies with `place_component`, or to download the .skp and tell you
  where it is, for `load_component`. These tools can't download from 3D Warehouse by themselves.
- No suitable component: mark each spot with a flat circle of the right diameter (`create_circle`
  with `fill: false`, grouped and named, for example "Árbol pendiente") on a "Marcadores" tag, and
  ask the user which component to use.

## 10. Openings and solid tools

- Door or window through a grouped wall:
  - With Pro: a box that passes fully through the wall where the opening goes, then
    `solid_subtract` (target: the wall, tool: that box).
  - Any edition: build the wall around the opening from boxes (two piers, a lintel and, for a
    window, a sill wall), then `create_group` them as one wall.
- Every solid tool answers with a new group and a new id; the old ids are listed in
  `replaced_ids`. The result keeps the target's name, tag and material. Carry on with the
  returned id.
- `outer_shell` merges solids in every edition; use it when `solid_union` needs Pro.

## 11. Tags and scenes

- Organize systems (walls, slabs, structure, new masses, markers) with `create_tag` and
  `assign_tag` so the user can hide and show them.
- A scene saves the tag visibility of the moment it is created. Before `create_scene`, check
  with `list_tags` that no tag is hidden only for temporary work (a tag you hid to look at
  something, the "Anterior" geometry, markers); the result's `hidden_tags` shows what the scene
  hides.
- A tag created after the scenes appears visible in them, even if you created it hidden. Right
  then, hide it in those scenes with `update_scene` (`hide_tags`).
- If you change a tag's visibility after scenes exist, review them: `list_scenes` shows the
  tags each one hides. Fix a scene with `update_scene` instead of deleting and recreating it:
  `show_tags` / `hide_tags` change only those tags in that scene, `tags: true` stores the
  current visibility, `camera: true` the current view, and `new_name` renames it.

## 12. Check your work

After each meaningful step, not after every call:

- `check_clashes` after adding or moving parts, also for pieces in different groups:
  - `crossing`: pairs that share volume. With Pro and solid groups, `volume` is the exact shared
    volume (`exact: true`). `exact: false` means only their bounding boxes were compared: check
    those with `get_entity` or a capture before calling them a clash.
  - `touching`: pairs in contact without sharing volume, such as walls meeting at a corner.
  - `box_overlap_only`: boxes overlap but the solids don't, such as a piece in the corner of an L.

  Crossings you didn't intend are errors to fix.
- No new piece may be left loose. Before reporting, run `check_orphans` (with `proposal` for the
  current one) and fix what appears: `isolated` (touches nothing and has nothing above it),
  `floating` (its chain of touching pieces never reaches the ground) and `below_ground`. Trees,
  people and furniture standing alone show up as isolated; leave those.
- Frame and capture: `set_standard_view` or `zoom_to_entities`, then `capture_view`.
- Really look: proportions against the inventory, heights against the maximum, roof profiles
  against the originals, gaps, parts floating or sunk into others, faces showing their back side
  (blue-grey in the default style), slopes and levels that changed. When the image is ambiguous,
  `get_entity` gives exact numbers.
- Fix what is wrong and capture again before telling the user it is done. Captures you show the
  user go to a file with `save_path` (a .png), and you send them (or give their paths).
- `undo` reverts the last call that changed the model; after it, look ids up again.

## 13. Corrections

When the user corrects you, and above all when they pass on a critique from someone else (a
teacher, a client, a reviewer), restate in one line the rule you understood before acting on it
("Entendido: lo nuevo no supera la altura del edificio existente"), then apply it to the rest of
the work. If the critique carries no concrete instruction ("se ve raro", "le falta algo"), ask
what to change instead of guessing.

## 14. Ornament, reliefs and graphic motifs

Petroglyphs, friezes, lattices with figures, carved panels, murals in relief: here the result is judged as
art, and a few clean, symmetric, isolated shapes on an empty field read as a child's drawing. Before the
first tool call, design to this standard:

- **Study the references for density and rhythm, not only for subjects.** Note how much of the field is
  covered (traditional pattern work is often ~50 % figure, 50 % background), how motifs repeat, and what
  fills the gaps (spirals, discs, dots, plants, small glyphs). Never leave large empty areas between a few
  big motifs.
- **Repeat, don't illustrate.** Design one or two modules (for example 1 × 1 m) that tile, plus a border
  band (step-fret, greca). Build each module once, make it a component (`create_component`), and tile it
  with `copy_entities` / `array_copies`: checkerboard of modules, mirrored copies (`mirror`) in alternate
  rows so it does not look like wallpaper, bands top and bottom. This is also far fewer tool calls than
  drawing every motif, and editing the module updates every copy.
- **Use noise so it looks carved by hand.** Generate the outlines with code in the workspace (Python with
  shapely), not by typing coordinates:
  - densify each outline (a point every ~1 cm) and displace it along its normal with fBm/Perlin noise,
    amplitude about 5–7 mm for a 1 m module;
  - vary stroke width along strokes with low-frequency noise;
  - simplify with a tolerance smaller than the noise amplitude, or the simplification erases the noise.
- **Model at least two relief levels.** A mass level (~2–3 cm proud of the wall or backing panel) and a
  detail level on top of it (~1–1.5 cm more): eyes, collars, fringes, scales, inner rings. Raised details
  read as carving; flat silhouettes read as stickers. Do not split shapes through their holes to make them
  extrudable (it leaves visible seams); put the inner detail on the upper level instead.
- **Preview the whole wall in 2D before modeling.** Render the tiled composition (matplotlib) and compare
  it with the references: density, scale of motifs against the wall, variety. Fix it there; once it is
  in SketchUp every change costs many calls. For a large piece, show the user that preview first.
- **Extrude on the wall plane.** `create_extrusion` with the points on the face plane and `normal`
  pointing out of the wall; one call per closed outline. Keep each wall's relief in a named group on its
  own tag; a thin backing panel in a contrasting material helps the relief read.
- **Captures:** tags you hid can come back when a scene is activated or updated. Before every capture,
  check with `list_tags` that the previous version is still hidden.

## 15. Report

Keep it short: the inventory you used (section 3), what you built or changed with its main
dimensions, the names of its groups and tags, the proposal it belongs to and the hidden proposals
still in the model, what you hid instead of deleting, any default you assumed, the stage you are
in and what you need the user to approve, and the captures (saved with `save_path` and sent to the
user).
