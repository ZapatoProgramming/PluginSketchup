// Turns extension answers and failures into MCP tool results. Error texts
// are written for Claude: what happened and what to do next.

import type { CallToolResult } from '@modelcontextprotocol/server';
import { BridgeRpcError, BridgeTimeoutError, BridgeUnavailableError } from './bridge-client.js';

const ERROR_NAMES: Record<number, string> = {
  [-32700]: 'parse_error',
  [-32600]: 'invalid_request',
  [-32601]: 'method_not_found',
  [-32602]: 'invalid_params',
  [-32603]: 'internal_error',
  [-32000]: 'no_model',
  [-32001]: 'entity_not_found',
  [-32002]: 'pro_required',
  [-32003]: 'operation_failed',
};

const HINTS: Record<number, string> = {
  [-32601]:
    'The SketchUp extension does not know this command; it may be older than this MCP server. Ask the user to update the Agent Bridge extension.',
  [-32602]: 'Fix the parameter named in "data" and call the tool again.',
  [-32603]: 'Something unexpected failed inside SketchUp; the details are in its Ruby Console.',
  [-32000]: 'Ask the user to open or create a model in SketchUp.',
  [-32001]:
    'Ids go stale after undo or manual edits in SketchUp; look the entities up again with find_entities or get_selection.',
  [-32002]: 'This needs SketchUp Pro. outer_shell works in every edition and can replace solid_union.',
  [-32003]:
    'SketchUp could not do it with these inputs; check the geometry (for solids: are both closed volumes?) or try smaller values.',
};

interface CaptureResult {
  mime: string;
  base64: string;
  [field: string]: unknown;
}

export function successResult(method: string, result: unknown): CallToolResult {
  if (method === 'capture_view' && isCapture(result)) {
    const { base64, ...details } = result;
    return {
      content: [
        { type: 'image', data: base64, mimeType: result.mime },
        { type: 'text', text: JSON.stringify(details) },
      ],
    };
  }
  return { content: [{ type: 'text', text: JSON.stringify(result ?? null) }] };
}

export function failureResult(error: unknown, port: number): CallToolResult {
  return { isError: true, content: [{ type: 'text', text: describeFailure(error, port) }] };
}

function describeFailure(error: unknown, port: number): string {
  if (error instanceof BridgeUnavailableError) {
    return [
      `SketchUp is not reachable on 127.0.0.1:${port} (${error.message}).`,
      'Ask the user to open SketchUp with the Agent Bridge extension installed. Its server starts automatically;',
      'if it was turned off, it can be started from Extensions > Agent Bridge > Iniciar servidor.',
    ].join(' ');
  }
  if (error instanceof BridgeTimeoutError) {
    return `${error.message}. SketchUp may still be working on it: check the model with get_model_info before retrying.`;
  }
  if (error instanceof BridgeRpcError) {
    const lines = [`${ERROR_NAMES[error.code] ?? 'error'} (${error.code}): ${error.message}`];
    if (error.data !== undefined) lines.push(`data: ${JSON.stringify(error.data)}`);
    const hint = HINTS[error.code];
    if (hint) lines.push(hint);
    return lines.join('\n');
  }
  const message = error instanceof Error ? error.message : String(error);
  return `Unexpected error in the SketchUp MCP server: ${message}`;
}

function isCapture(value: unknown): value is CaptureResult {
  if (typeof value !== 'object' || value === null) return false;
  const record = value as Record<string, unknown>;
  return typeof record.base64 === 'string' && typeof record.mime === 'string';
}
