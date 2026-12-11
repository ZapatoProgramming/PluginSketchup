// Entry point: reads the configuration, checks the catalog and serves MCP
// over stdio. stdout belongs to the protocol; log with console.error.

import { serveStdio } from '@modelcontextprotocol/server/stdio';
import packageJson from '../package.json' with { type: 'json' };
import { BridgeClient } from './bridge-client.js';
import { catalog } from './catalog.js';
import { inputSchema } from './schema.js';
import { createServer } from './server.js';

const DEFAULT_PORT = 9876;
const DEFAULT_TIMEOUT_MS = 60_000;

function readInteger(name: string, fallback: number, min: number, max: number): number {
  const raw = process.env[name];
  if (raw === undefined || raw.trim() === '') return fallback;
  const value = Number(raw);
  if (Number.isInteger(value) && value >= min && value <= max) return value;
  console.error(`[sketchup-mcp] ignoring ${name}=${raw} (expected an integer from ${min} to ${max}); using ${fallback}`);
  return fallback;
}

// Fail at startup, with a clear message, rather than serve a broken tool list.
try {
  catalog.commands.forEach(inputSchema);
} catch (error) {
  console.error(`[sketchup-mcp] invalid command catalog: ${error instanceof Error ? error.message : String(error)}`);
  process.exit(1);
}

const client = new BridgeClient({
  port: readInteger('SKETCHUP_PORT', DEFAULT_PORT, 1024, 65_535),
  timeoutMs: readInteger('SKETCHUP_TIMEOUT_MS', DEFAULT_TIMEOUT_MS, 1_000, 600_000),
});

const connection = serveStdio(() => createServer(catalog, client, packageJson.version), {
  onerror: (error) => console.error(`[sketchup-mcp] ${error.message}`),
});

function shutdown(): void {
  client.close();
  void connection.close().finally(() => process.exit(0));
}

process.stdin.on('end', shutdown);
process.on('SIGINT', shutdown);
process.on('SIGTERM', shutdown);

console.error(`[sketchup-mcp] ready: ${catalog.commands.length} tools, SketchUp expected on 127.0.0.1:${client.port}`);
