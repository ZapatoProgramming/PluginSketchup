# Design moves

Moves for building the options of a design plan, grouped by what they solve. For each one:
when it fits, how to model it with the SketchUp tools, and what to watch out for. A good option
combines two or three moves around one idea; more than that is usually noise.

In an existing model, start with the moves that reuse its own pieces (composition), and add
moves from the other groups only where the reading of the project asks for them.

## Contents

1. Composition with existing pieces
2. Thresholds and outdoor rooms
3. Light and climate
4. Section
5. Old and new

## 1. Composition with existing pieces

**Extend the bar.** Add bays along the axis of an existing wing.
- Fits: the program grows and the wing has a clear direction.
- Model: `copy_entities` on the last bay (walls, roof, columns) with `vector` = one bay along
  the axis; `array_copies` for several.
- Watch: monotony. Break it with a void, a setback or a change of height at a meaningful point
  (the entrance, a courtyard).

**Mirror around a courtyard.** Repeat a wing on the other side of a void.
- Fits: there is room to form a courtyard and the program needs an outdoor room.
- Model: `copy_entities` with `mirror` and `center` on the courtyard's axis.
- Watch: too much symmetry. Shift one wing by half a bay or shorten it to open a corner.

**Turn a piece.** Rotate a copy to answer a view, the street, the sun or the site geometry.
- Fits: the site has a direction the building ignores.
- Model: `copy_entities` with `rotation` about a corner (`center`), then adjust.
- Watch: the angle must come from something you can name (the street, the view, the sun). An
  arbitrary angle reads as a whim.

**Shift (desfase).** Slide copies by part of a bay.
- Fits: long facades, entrances that need marking, pockets of shade.
- Model: `copy_entities` or `move_entities` by half or a third of the bay.
- Watch: keep shifts on the grid of the project.

**Cantilever (volado).** Extend an upper floor or a roof beyond the one below.
- Fits: shading an entrance or a terrace, marking the main facade.
- Model: `copy_entities` of the slab or upper volume, `move_entities` outward; or
  `push_pull` on its face.
- Watch: about a third of the back span at most, and something must visibly carry it.

**Cut a void (vaciado).** Subtract a volume to make a courtyard, a double height or a covered
square.
- Fits: deep plans without light, a mass that needs breathing room.
- Model: with Pro, `create_box` for the void and `solid_subtract` on a copy of the mass in the
  proposal (never on the existing piece without permission). Without Pro, rebuild the mass
  around the void from boxes.
- Watch: a courtyard needs a width of at least half its height to get light.

**Link (puente, enlace).** A light, lower volume joining two bars.
- Fits: separate buildings that need connecting, old and new that should not touch.
- Model: `create_box` or `create_extrusion` between the two faces, lower than both.
- Watch: the link stays secondary: lower, narrower and lighter than what it joins.

**Step down (escalonamiento).** Heights decrease toward neighbors, the street or a garden.
- Fits: big programs next to small neighbors, sloping sites.
- Model: copies of the volume at decreasing heights (`scale_entities` in z or new boxes).
- Watch: the highest point stays at or below the existing maximum unless the architect allows
  more.

## 2. Thresholds and outdoor rooms

**Portico or gallery.** A covered route along a facade.
- Fits: hot or rainy climates, public buildings, a facade without an entrance sequence.
- Model: one column (`create_box`, or a copy of an existing one), `array_copies` along the
  facade at the project's bay, a slab with `create_slab`.
- Watch: height between 3 and 4.5 m, depth of at least 2.5 m to be usable.

**Forecourt or plaza.** A setback that creates an arrival space.
- Fits: entrances that open straight onto the street, public programs.
- Model: a slab for the paved area, a step or a low wall to mark its edge.
- Watch: it needs an edge (trees, a bench, a portico) or it reads as leftover space.

**Courtyard.** An outdoor room enclosed by the building.
- Fits: deep plans, hot climates, programs that need calm.
- Model: arrange wings around it with `copy_entities`, or cut it as a void.
- Watch: proportion between 1:1 and 1:2 (width to height) for light and air.

**Terrace or roof garden.** Use a flat roof.
- Fits: flat roofs with access, dense sites.
- Model: a parapet with `create_extrusion` around the edge, a pergola with `array_copies`.
- Watch: only on roofs that are flat in the existing typology; keep drains and falls.

## 3. Light and climate

**Lattice (celosía) or vertical fins.** A screen of slender elements.
- Fits: east and west facades, privacy, giving a plain volume texture.
- Model: one fin with `create_box`, `array_copies` along the facade. For low east or west sun,
  fin depth about equal to the spacing.
- Watch: on a facade facing the pole it only blocks views; there it has to be about privacy.

**Deep overhang or brise-soleil.** Horizontal shading.
- Fits: facades facing the equator (high sun).
- Model: `create_slab` or `push_pull` with `as_group` from the roof edge.
- Watch: horizontal shading hardly works on east and west facades; use fins there.

**Skylights, clerestories, sawtooth (shed).** Light from above.
- Fits: deep plans, workshops, galleries.
- Model: in the existing roof type, boxes rising from the roof; a sawtooth only if the
  typology allows it or the architect opens it.
- Watch: in hot climates, glazing faces the pole or is shaded.

**Pergola.** Light filtered over a terrace or a route.
- Model: beams with `array_copies` on two lines of columns.

## 4. Section

**Double height.** The main space or the entrance rises through two levels.
- Model: leave out the slab over that area (`create_slab` with a smaller outline, or a void).
- Watch: link it to the route so people actually experience it.

**Split levels.** Floors follow the terrain in half levels.
- Fits: sloping sites.
- Model: slabs at stepped heights with `create_slab`, stairs or ramps between them.
- Watch: ramps at most 8 % with landings.

**Roof as fifth facade.** The roof is designed: a terrace, skylights, a garden.
- Fits: buildings seen from above, dense contexts.

## 5. Old and new

**Continuity.** The extension reads as the same building: same profile, bay, heights and roof.
- Fits: unfinished buildings, extensions of the same program, a strong existing building.
- Model: almost all `copy_entities` of existing pieces.

**Respectful contrast.** The new piece is lighter, lower or more open, and does not compete.
- Fits: heritage or strong buildings, a different program.
- Model: simple volumes set back from the old facade, lower than its eaves.
- Watch: contrast in weight and transparency, not in height or loudness.

**Joint (junta).** A recessed link between old and new, 1–3 m wide, glazed or open.
- Fits: almost any extension: the old one reads intact and the junction is resolved.
- Model: a narrow, lower box between the two, set back from both facades.
