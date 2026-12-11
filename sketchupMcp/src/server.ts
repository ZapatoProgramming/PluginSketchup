// The MCP server: one tool per catalog command, each forwarded to SketchUp.

import { McpServer, type ToolAnnotations } from '@modelcontextprotocol/server';
import type { BridgeClient } from './bridge-client.js';
import type { Catalog, CommandSchema } from './catalog.js';
import { failureResult, successResult } from './results.js';
import { inputSchema } from './schema.js';

// Read by the client at startup even when the tools themselves are deferred,
// so it opens with WHEN to use the server, then HOW.
export const INSTRUCTIONS = `Live control of the SketchUp model the user has open on this computer: draw, extrude, move, group, paint, tag, set scenes and the camera, and capture the view to see the result.
When to use: whenever the user wants to draw, model, build, design, change, inspect, organize or show something in 3D, in any language: a house, a room, walls, a roof, a floor plan to extrude, stairs, furniture, a part, a terrain or a mock-up, or anything about "my model". Use it even if they do not name SketchUp (e.g. "dibuja una casa de 8 × 10 m", "modela una mesa", "levanta los muros", "pinta el techo de rojo", "¿qué hay en mi modelo?"). Prefer these tools over writing Ruby scripts, .skp files or code that generates 3D geometry; offer those only if the user asks for them.
If a SketchUp modeling skill (sketchup-modeling) is available, read it before the first change to the model.
When the user gives you design freedom or asks for ideas, options or proposals ("tienes libertad", "¿qué harías tú?", "dame opciones"), work as the architect's colleague: read the design-partner skill if available, and present a design plan with 2–3 distinct options and a recommendation before modeling anything.
How to use:
- Start with ping (is SketchUp reachable, which unit plain numbers use, Pro or not). At the start of every turn call get_model_info and look ids up again with find_entities or get_selection: the user edits the model between messages and old ids go stale.
- Lengths: plain numbers use the configured unit (meters by default; ping reports it as protocol_units). Any length also accepts text with units, e.g. "250mm" or "2.5m". Angles are degrees. Axes: x red, y green, z up.
- All points, vectors and bounds are model coordinates, also inside groups. A result with coordinates: "local" is inside a component with several copies; transform things there with local: true.
- Entities are referenced by the "id" returned in earlier results. Tags, materials, scenes and component definitions are referenced by name.
- Keep each part in its own group: create_box, create_extrusion, create_slab, push_pull with as_group and array_copies all return groups, so new geometry does not merge with what is already there.
- Before adding or transforming volumes in an existing model, inventory its design DNA (each roof's profile from its faces, eave and parapet heights, bay depth, column grid and section, wall thickness and type) and build from it: copy_entities duplicates existing pieces (a roof, a bay, a column, a wall inside a wing) with a move, rotation, scale or mirror, so reuse them instead of inventing new profiles. Derive extensions from what exists (copy, mirror, rotate, extend); if that is too repetitive, vary the composition with the same pieces (turns, offsets, overhangs, voids), not with new elements. Reference images bring detail, not typology; design freedom is in the composition, never the typology. Nothing new rises above the current maximum height without the user's permission. Show plain masses in the same standard views as the existing model (capture_view hide_tags/show_tags gives before/after without touching the model; save comparison captures with save_path and send them to the user) and wait for approval before detailing.
- When the user corrects you, or passes on someone else's critique, restate in one line the rule you understood; if the critique has no concrete instruction, ask what to change.
- Never model trees or people from primitives: place real components (list_components, load_component for a .skp on this computer) or mark the spot and ask the user.
- When improving an existing model, keep its functional traits (roof slopes, parapets, drains, levels, thicknesses): inspect a group with find_entities (within_id) and get_entity (face normal and slope) before replacing anything, add geometry rather than replace it, and hide with tags rather than delete. Ask before deleting or exploding geometry the user made.
- Apply materials only when the user asked for them; apply_material with material: null removes one.
- Solid tools return a new group with a new id (replaced_ids lists the old ones). check_clashes separates crossing (shared volume; exact with Pro), touching, and box_overlap_only (boxes overlap, solids don't), also across groups.
- Each design option is a proposal: pass proposal (e.g. "Propuesta B") to the tools that create groups, tags and scenes, and give copies the current proposal's tag and proposal (copy_entities / array_copies tag + proposal) so they don't keep the original's. Before replacing a proposal, find_adjacent (deep: true) shows what was adjusted for it; update or hide that in the same turn. Report hidden proposals (list_proposals) at the end of each stage; when the user approves the new version, ask once whether to purge them (purge_proposal removes pieces, tags and scenes).
- No new piece may be left loose: run check_orphans (proposal) before reporting and fix what it finds.
- A tag created after the scenes shows in all of them even if created hidden: hide it there right away with update_scene (hide_tags).
- A scene saves the tag visibility of the moment it is created: before create_scene, check list_tags for tags hidden only for temporary work; after changing tag visibility, review existing scenes (list_scenes shows the tags each hides) and fix them with update_scene instead of recreating them.
- Every tool that changes the model is exactly one undo step; use undo to revert the last one.
- After changing the model, use capture_view to look at the result before telling the user it is done.
- If SketchUp is not reachable, tell the user how to start it instead of retrying.`;

// Tools the client should treat as destructive (hard to take back without undo).
const DESTRUCTIVE = new Set(['undo', 'delete_entities', 'delete_tag', 'delete_scene', 'explode', 'purge_proposal']);

export function createServer(catalog: Catalog, client: BridgeClient, version: string): McpServer {
  const server = new McpServer(
    { name: 'sketchup-agent-bridge', version },
    { capabilities: { tools: {} }, instructions: INSTRUCTIONS },
  );
  for (const command of catalog.commands) {
    registerCommand(server, command, client);
  }
  return server;
}

function registerCommand(server: McpServer, command: CommandSchema, client: BridgeClient): void {
  server.registerTool(
    command.name,
    {
      description: command.description,
      inputSchema: inputSchema(command),
      annotations: annotationsFor(command),
    },
    async (args) => {
      try {
        return successResult(command.name, await client.call(command.name, args as Record<string, unknown>));
      } catch (error) {
        return failureResult(error, client.port);
      }
    },
  );
}

function annotationsFor(command: CommandSchema): ToolAnnotations {
  const destructive = DESTRUCTIVE.has(command.name) || command.name.startsWith('solid_');
  if (!command.mutates && !destructive) {
    return { readOnlyHint: true, openWorldHint: false };
  }
  return { readOnlyHint: false, destructiveHint: destructive, openWorldHint: false };
}
