// Bundles the server and all its dependencies into build/server/index.js,
// so the .mcpb package needs no node_modules.
//
// Also copies that bundle into the Claude Code plugin
// (../plugins/claude-code/server/sketchup-mcp.mjs) and gives the plugin the
// version in package.json, so the plugin installs straight from the
// repository with no build. Commit the copied bundle.

import { build } from 'esbuild';
import { copyFileSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

await build({
  entryPoints: ['src/index.ts'],
  outfile: 'build/server/index.js',
  bundle: true,
  platform: 'node',
  target: 'node20',
  format: 'esm',
  legalComments: 'none',
  // Lets bundled CommonJS dependencies call require() inside an ES module.
  banner: {
    js: "import { createRequire as __createRequire } from 'node:module'; const require = __createRequire(import.meta.url);",
  },
  logLevel: 'info',
});

const plugin = join('..', 'plugins', 'claude-code');
mkdirSync(join(plugin, 'server'), { recursive: true });
copyFileSync('build/server/index.js', join(plugin, 'server', 'sketchup-mcp.mjs'));

const { version } = JSON.parse(readFileSync('package.json', 'utf8'));
const pluginJsonPath = join(plugin, '.claude-plugin', 'plugin.json');
const pluginJson = JSON.parse(readFileSync(pluginJsonPath, 'utf8'));
if (pluginJson.version !== version) {
  pluginJson.version = version;
  writeFileSync(pluginJsonPath, `${JSON.stringify(pluginJson, null, 2)}\n`);
}
console.log(`copied the server into ${join(plugin, 'server', 'sketchup-mcp.mjs')} (plugin version ${version})`);
