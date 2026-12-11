// Turns catalog parameters into Zod schemas (what Claude sees as the tool's
// input schema). Fine-grained checks (positive lengths, existing entities...)
// stay in the extension, which answers with precise invalid_params errors.

import * as z from 'zod';
import type { CommandSchema, ParamSchema } from './catalog.js';

export class UnknownParamTypeError extends Error {
  constructor(
    readonly command: string,
    readonly type: string,
  ) {
    super(`Command "${command}" has a parameter of unknown type "${type}"; teach src/schema.ts about it.`);
    this.name = 'UnknownParamTypeError';
  }
}

const LENGTH = 'a number in the configured unit (meters by default, see ping.protocol_units) or text with units such as "250mm", "2.5m" or "10\'"';

const TYPE_HINTS: Record<string, string> = {
  length: `Length: ${LENGTH}.`,
  angle: 'Degrees.',
  point: `[x, y, z]; each coordinate is ${LENGTH}.`,
  points: `List of [x, y, z] points; each coordinate is ${LENGTH}.`,
  displacement: `[dx, dy, dz]; each component is ${LENGTH}.`,
  vector: 'Direction [x, y, z], unitless (e.g. [0, 0, 1] points up).',
  scale: 'One uniform factor, or [sx, sy, sz].',
  color: '"#RRGGBB", [r, g, b] with values 0-255, or a color name.',
  entity_id: 'Entity id (the "id" field from earlier results).',
  entity_ids: 'List of entity ids (the "id" fields from earlier results).',
};

const KIND_LABELS: Record<string, string> = {
  face: 'a face',
  edge: 'an edge',
  group: 'a group',
  instance: 'a component instance',
  container: 'a group or a component instance',
};

/** Input schema for one command: a strict object, so unknown keys are rejected. */
export function inputSchema(command: CommandSchema): z.ZodObject {
  const shape: Record<string, z.ZodType> = {};
  for (const param of command.params) {
    shape[param.name] = paramSchema(command.name, param);
  }
  return z.strictObject(shape);
}

export function paramSchema(command: string, param: ParamSchema): z.ZodType {
  const base = param.nullable ? baseSchema(command, param).nullable() : baseSchema(command, param);
  const schema = param.required ? base : base.optional();
  const description = describe(param);
  return description ? schema.describe(description) : schema;
}

function baseSchema(command: string, param: ParamSchema): z.ZodType {
  switch (param.type) {
    case 'string':
      return z.string();
    case 'integer':
      return withRange(z.number().int(), param);
    case 'number':
      return withRange(z.number(), param);
    case 'boolean':
      return z.boolean();
    case 'enum':
      return enumOf(command, param);
    case 'length':
      return length();
    case 'angle':
      return z.number();
    case 'point':
    case 'displacement':
      return triple(length);
    case 'points':
      return z.array(triple(length)).min(param.min ?? 1);
    case 'vector':
      return triple(z.number);
    case 'scale':
      return z.union([z.number(), triple(z.number)]);
    case 'color':
      return z.union([z.string(), z.array(z.number().int()).min(3).max(4)]);
    case 'entity_id':
      return z.number().int();
    case 'entity_ids':
      return z.array(z.number().int()).min(param.min ?? 1);
    case 'strings':
      return z.array(z.string()).min(param.min ?? 1);
    default:
      throw new UnknownParamTypeError(command, param.type);
  }
}

function length(): z.ZodType {
  return z.union([z.number(), z.string()]);
}

// Fixed-size arrays rather than z.tuple: plain items/minItems/maxItems JSON
// Schema is understood by every MCP client.
function triple(item: () => z.ZodType): z.ZodType {
  return z.array(item()).length(3);
}

function withRange(schema: z.ZodNumber, param: ParamSchema): z.ZodNumber {
  let ranged = schema;
  if (param.min !== undefined) ranged = ranged.min(param.min);
  if (param.max !== undefined) ranged = ranged.max(param.max);
  return ranged;
}

function enumOf(command: string, param: ParamSchema): z.ZodType {
  const [first, ...rest] = param.values ?? [];
  if (first === undefined) throw new UnknownParamTypeError(command, 'enum without values');
  return z.enum([first, ...rest]);
}

function describe(param: ParamSchema): string | undefined {
  const parts: string[] = [];
  if (param.doc) parts.push(param.doc);
  const hint = TYPE_HINTS[param.type];
  if (hint) parts.push(hint);
  const kind = param.kind ? KIND_LABELS[param.kind] : undefined;
  if (kind) parts.push(param.type === 'entity_ids' ? `Each must be ${kind}.` : `Must be ${kind}.`);
  if (param.positive) parts.push('Must be greater than zero.');
  if (param.nonzero) parts.push('Must not be zero.');
  if (param.nullable) parts.push('null is a valid value (see the tool description).');
  if (param.default !== undefined) parts.push(`Default: ${JSON.stringify(param.default)}.`);
  return parts.length > 0 ? parts.join(' ') : undefined;
}
