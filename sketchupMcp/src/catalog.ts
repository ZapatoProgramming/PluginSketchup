// The command catalog exported from the SketchUp extension
// (npm run catalog). One MCP tool is registered per command.

import catalogJson from './catalog.json' with { type: 'json' };

export interface ParamSchema {
  name: string;
  type: string;
  required: boolean;
  default?: unknown;
  values?: string[];
  kind?: string;
  min?: number;
  max?: number;
  positive?: boolean;
  nonzero?: boolean;
  /** An explicit null is a value of its own (e.g. "no material"). */
  nullable?: boolean;
  /** What the parameter means, when its type alone does not say. */
  doc?: string;
}

export interface CommandSchema {
  name: string;
  description: string;
  mutates: boolean;
  params: ParamSchema[];
}

export interface Catalog {
  extension_version: string;
  commands: CommandSchema[];
}

export const catalog: Catalog = catalogJson as Catalog;
