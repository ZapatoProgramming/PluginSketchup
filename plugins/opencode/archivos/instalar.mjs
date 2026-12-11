// Installs SketchUp Agent Bridge for OpenCode (desktop app or terminal): copies
// the MCP server and the skills into OpenCode's global config folder and adds
// the server to its opencode.json(c). Running it again updates everything.
// "Instalar en Mac.command" and "Instalar en Windows.cmd" open it with Node.
//
//   node instalar.mjs
//
// Messages are in Spanish: the person running it is the SketchUp user.

import { copyFileSync, cpSync, existsSync, mkdirSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { homedir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const SERVER_NAME = 'sketchup';
const MIN_NODE_MAJOR = 20;

const here = dirname(fileURLToPath(import.meta.url));

// In the release zip, server/ and skills/ sit next to this file. In the
// repository they are the Claude Code plugin's, so there is one copy of each.
function findSource() {
  for (const root of [here, join(here, '..', '..', 'claude-code')]) {
    const server = join(root, 'server', 'sketchup-mcp.mjs');
    const skills = join(root, 'skills');
    if (existsSync(server) && existsSync(skills)) return { server, skills };
  }
  throw new Error(`No encuentro server/sketchup-mcp.mjs ni skills/ junto a ${here}. Descomprime el zip completo y vuelve a intentarlo.`);
}

// OpenCode reads its global config from $XDG_CONFIG_HOME/opencode, which is
// ~/.config/opencode on macOS, Linux and Windows alike.
function openCodeConfigDir() {
  const base = process.env.XDG_CONFIG_HOME || join(homedir(), '.config');
  return join(base, 'opencode');
}

function copyServer(serverSource, configDir) {
  const target = join(configDir, 'sketchup-agent-bridge', 'sketchup-mcp.mjs');
  mkdirSync(dirname(target), { recursive: true });
  copyFileSync(serverSource, target);
  return target;
}

// Each skill folder replaces the installed one, so files dropped from a newer
// version don't linger.
function copySkills(skillsSource, configDir) {
  const names = readdirSync(skillsSource, { withFileTypes: true })
    .filter((entry) => entry.isDirectory())
    .map((entry) => entry.name);
  for (const name of names) {
    const target = join(configDir, 'skills', name);
    rmSync(target, { recursive: true, force: true });
    cpSync(join(skillsSource, name), target, {
      recursive: true,
      filter: (path) => !path.endsWith('.DS_Store'),
    });
  }
  return names;
}

// --- opencode.json(c) -------------------------------------------------------

// JSON with comments and trailing commas, as OpenCode accepts it.
function parseJsonc(text) {
  const source = text.replace(/^﻿/, '');
  let out = '';
  let i = 0;

  const skipComment = (at) => {
    if (source[at] === '/' && source[at + 1] === '/') {
      const end = source.indexOf('\n', at);
      return end === -1 ? source.length : end;
    }
    if (source[at] === '/' && source[at + 1] === '*') {
      const end = source.indexOf('*/', at + 2);
      return end === -1 ? source.length : end + 2;
    }
    return at;
  };

  // The next character that is neither whitespace nor inside a comment.
  const nextSignificant = (from) => {
    let at = from;
    while (at < source.length) {
      if (/\s/.test(source[at])) at++;
      else {
        const after = skipComment(at);
        if (after === at) return source[at];
        at = after;
      }
    }
    return undefined;
  };

  while (i < source.length) {
    const char = source[i];
    if (char === '"') {
      let end = i + 1;
      while (end < source.length && source[end] !== '"') end += source[end] === '\\' ? 2 : 1;
      out += source.slice(i, end + 1);
      i = end + 1;
      continue;
    }
    const afterComment = skipComment(i);
    if (afterComment !== i) {
      i = afterComment;
      continue;
    }
    if (char === ',' && ['}', ']'].includes(nextSignificant(i + 1))) {
      i++;
      continue;
    }
    out += char;
    i++;
  }
  return JSON.parse(out);
}

const isObject = (value) => typeof value === 'object' && value !== null && !Array.isArray(value);

// The server entry, in OpenCode 2's shape (mcp.servers.<name>). Code Mode is
// off so the tools stay on the model's own tool list and capture_view's image
// reaches the model. Node is named by its full path: the desktop app may not
// see the PATH of a terminal.
function serverEntry(nodePath, serverPath) {
  return { type: 'local', command: [nodePath, serverPath], codemode: false };
}

// Adds the entry to the config object. Other servers stay as they are, also
// those written the older way straight under "mcp": OpenCode reads both.
// Returns false when the config already had exactly this entry.
function addServer(config, entry) {
  const mcp = isObject(config.mcp) ? config.mcp : {};
  const servers = isObject(mcp.servers) ? mcp.servers : {};
  const oldStyle = isObject(mcp[SERVER_NAME]);
  if (!oldStyle && JSON.stringify(servers[SERVER_NAME]) === JSON.stringify(entry)) return false;
  // An older entry under the same name would compete with this one.
  if (oldStyle) delete mcp[SERVER_NAME];
  servers[SERVER_NAME] = entry;
  mcp.servers = servers;
  config.mcp = mcp;
  return true;
}

function registerServer(configDir, entry) {
  const existing = ['opencode.jsonc', 'opencode.json'].map((name) => join(configDir, name)).find(existsSync);
  const file = existing ?? join(configDir, 'opencode.json');
  const text = existing ? readFileSync(existing, 'utf8') : '';

  let config;
  try {
    config = text.trim() === '' ? { $schema: 'https://opencode.ai/config.json' } : parseJsonc(text);
  } catch {
    config = undefined;
  }
  if (!isObject(config)) return { file, status: 'manual' };

  if (!addServer(config, entry)) return { file, status: 'unchanged' };

  let backup;
  if (existing) {
    backup = `${existing}.bak`;
    copyFileSync(existing, backup);
  }
  mkdirSync(configDir, { recursive: true });
  writeFileSync(file, `${JSON.stringify(config, null, 2)}\n`);
  return { file, status: 'written', backup };
}

// --- main -----------------------------------------------------------------

function main() {
  console.log('SketchUp Agent Bridge para OpenCode\n');

  const major = Number(process.versions.node.split('.')[0]);
  if (major < MIN_NODE_MAJOR) {
    throw new Error(
      `Tienes Node.js ${process.versions.node} y hace falta la ${MIN_NODE_MAJOR} o más nueva. Instala la versión LTS de https://nodejs.org y vuelve a abrir el instalador.`,
    );
  }

  const source = findSource();
  const configDir = openCodeConfigDir();

  const serverPath = copyServer(source.server, configDir);
  console.log(`- Conector de SketchUp copiado en ${serverPath}`);

  const skills = copySkills(source.skills, configDir);
  console.log(`- Skills instaladas: ${skills.join(', ')}`);

  const entry = serverEntry(process.execPath, serverPath);
  const result = registerServer(configDir, entry);
  if (result.status === 'manual') {
    console.log(`\nNo pude leer ${result.file}: no lo toqué. Ábrelo con un editor de texto y agrega esto dentro de "mcp" > "servers":\n`);
    console.log(`"${SERVER_NAME}": ${JSON.stringify(entry, null, 2)}\n`);
    process.exitCode = 1;
    return;
  }
  if (result.status === 'unchanged') {
    console.log(`- OpenCode ya tenía configurado SketchUp (${result.file})`);
  } else {
    console.log(`- SketchUp agregado a la configuración de OpenCode (${result.file})`);
    if (result.backup) console.log(`  Copia del archivo anterior: ${result.backup}`);
  }

  console.log('\nListo. Si OpenCode está abierto, ciérralo por completo y vuelve a abrirlo.');
}

try {
  main();
} catch (error) {
  console.error(`\nNo se pudo instalar: ${error instanceof Error ? error.message : String(error)}`);
  process.exitCode = 1;
}
