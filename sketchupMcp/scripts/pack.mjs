// Builds dist/sketchup.mcpb: writes build/manifest.json (version from
// package.json, tool list from the catalog) and runs `mcpb pack`.
// Also zips each of the plugin's skills into dist/<skill>.skill, for Claude
// Desktop's Chat (a .mcpb cannot carry skills).
// Run `npm run build` first (`npm run pack` does both).

import { execFileSync } from 'node:child_process';
import { mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { basename, join, relative, sep } from 'node:path';
import { zipSync } from 'fflate';

const readJson = (path) => JSON.parse(readFileSync(path, 'utf8'));

const packageJson = readJson('package.json');
const catalog = readJson('src/catalog.json');
const manifest = readJson('manifest.base.json');

manifest.version = packageJson.version;
manifest.tools = catalog.commands.map(({ name, description }) => ({ name, description }));

writeFileSync('build/manifest.json', `${JSON.stringify(manifest, null, 2)}\n`);
mkdirSync('dist', { recursive: true });

// Run the mcpb CLI with this same Node, without a shell (works on macOS and Windows).
const mcpbRoot = join('node_modules', '@anthropic-ai', 'mcpb');
const mcpbCli = join(mcpbRoot, readJson(join(mcpbRoot, 'package.json')).bin);
execFileSync(process.execPath, [mcpbCli, 'pack', 'build', 'dist/sketchup.mcpb'], { stdio: 'inherit' });

// A .skill file is a zip whose entries sit under the skill's folder name.
function packSkill(skillDir) {
  const skillName = basename(skillDir);
  const entries = {};
  for (const file of readdirSync(skillDir, { recursive: true, withFileTypes: true })) {
    if (!file.isFile() || file.name === '.DS_Store') continue;
    const path = join(file.parentPath, file.name);
    const inZip = [skillName, ...relative(skillDir, path).split(sep)].join('/');
    entries[inZip] = readFileSync(path);
  }
  writeFileSync(`dist/${skillName}.skill`, zipSync(entries));
  console.log(`packed dist/${skillName}.skill (${Object.keys(entries).join(', ')})`);
}

const skillsDir = join('..', 'plugins', 'claude-code', 'skills');
for (const entry of readdirSync(skillsDir, { withFileTypes: true })) {
  if (entry.isDirectory()) packSkill(join(skillsDir, entry.name));
}
