// The list of blips is sound, and the ones our scripts use are in it. Then it gives xel_core what the staff's
// blip picker needs: the list for the server, the names in the order of the pictures for the page, and the picture
// itself. `--check`: only says whether those are up to date.
// The list (docs/.vitepress/theme/blips.json) and its picture (docs/public/blips.webp) are made from photographs of the game's map.
import { readFileSync, readdirSync, statSync, writeFileSync, copyFileSync, existsSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const { groups, blips } = JSON.parse(readFileSync(join(root, 'docs/.vitepress/theme/blips.json'), 'utf8'));
const wrong = [];
const names = new Set(blips.map(b => b[0]));
if (names.size !== blips.length) wrong.push('a blip is there twice');
for (const [name, group] of blips) {
  if (!/^(blip_[a-z0-9_]+|0x[0-9A-F]{8})$/.test(name)) wrong.push(`${name} isn't a name`);
  if (!groups[group]) wrong.push(`${name}: no such family`);
}
// The client knows what has no pin by the beginning of its name: it must be right for every name.
const code = readFileSync(join(root, 'resources/xel_core/client/places.luau'), 'utf8');
const starts = [...code.slice(code.indexOf('NO_PIN = {')).split('}')[0].matchAll(/"(\w+)"/g)].map(m => `blip_${m[1]}`);
const after = new Set([...code.slice(code.indexOf('PIN_AFTER_ALL = {')).split('}')[0].matchAll(/(\w+) = true/g)].map(m => `blip_${m[1]}`));
for (const [name, , pin] of blips) {
  if (name.startsWith('blip_') && pin && !after.has(name) && starts.some(s => name.startsWith(s))) wrong.push(`${name} has a pin, but NO_PIN in xel_core/client/places.luau says it hasn't`);
}
const black = blips.filter(([name, , pin]) => name.startsWith('blip_') && !pin && !starts.some(s => name.startsWith(s))).map(b => b[0]);
const walk = dir => readdirSync(dir).flatMap(f => { const p = join(dir, f); return statSync(p).isDirectory() ? walk(p) : p.endsWith('.luau') ? [p] : []; });
for (const file of walk(join(root, 'resources'))) {
  for (const [, name] of readFileSync(file, 'utf8').matchAll(/icon\s*=\s*"(blip_\w+)"/g)) {
    if (!names.has(name)) wrong.push(`${file.slice(root.length + 1)}: ${name} isn't in the list`);
  }
}
if (process.argv.includes('--black')) console.log(`stay black: ${black.join(' ')}`);

// What xel_core gets. The families' names are the locales' `blip.family_<n>`, so each language has them all.
const { tile, columns } = JSON.parse(readFileSync(join(root, 'docs/.vitepress/theme/blips.json'), 'utf8'));
const rows = Math.ceil(blips.length / columns);
const core = join(root, 'resources/xel_core');
const lua = s => `"${s.replace(/\\/g, '\\\\').replace(/"/g, '\\"')}"`;
const server = `-- Made by tools/blips.mjs from docs/.vitepress/theme/blips.json: change that, then run it.
-- The game's map icons, in the order of their pictures in ui/blips.webp. Each is
-- {name, family, whether it stands on a pin, what it shows in English or ""}; the
-- families' names are the locales' "blip.family_<n>". byName has the same lines by their
-- name: Core.blips.byName["blip_store_bar"], nil for an icon there isn't.
Core.blips = {
\tfamilies = ${groups.length},
\tlist = {
${blips.map(([name, group, pin, what]) => `\t\t{ ${lua(name)}, ${group + 1}, ${pin ? 'true' : 'false'}, ${lua(what || '')} },`).join('\n')}
\t},
\tbyName = {},
}
for _, b in Core.blips.list do
\tCore.blips.byName[b[1]] = b
end
`;
const page = `// Made by tools/blips.mjs from docs/.vitepress/theme/blips.json: change that, then run it.
// The names of the game's map icons, in the order of their pictures in blips.webp.
'use strict';

const BLIPS = ${JSON.stringify({ tile, columns, rows, names: blips.map(b => b[0]) })};
`;
for (const lang of ['en', 'fr']) {
  const text = readFileSync(join(core, `locales/${lang}.luau`), 'utf8');
  groups.forEach((_, i) => { if (!text.includes(`["blip.family_${i + 1}"]`)) wrong.push(`locales/${lang}.luau has no "blip.family_${i + 1}" (${groups[i]})`); });
}
const made = [
  [join(core, 'server/blips.luau'), server],
  [join(core, 'ui/blips.js'), page],
];
const picture = [join(root, 'docs/public/blips.webp'), join(core, 'ui/blips.webp')];
const same = (file, text) => existsSync(file) && readFileSync(file, 'utf8').replace(/\r/g, '') === text;
const old = made.filter(([file, text]) => !same(file, text)).map(([file]) => file);
if (!existsSync(picture[1]) || !readFileSync(picture[0]).equals(readFileSync(picture[1]))) old.push(picture[1]);
if (process.argv.includes('--check')) {
  for (const file of old) wrong.push(`${file.slice(root.length + 1)} is old. Run: node tools/blips.mjs`);
} else if (!wrong.length) {
  for (const [file, text] of made) writeFileSync(file, text);
  copyFileSync(...picture);
  if (old.length) console.log(`written: ${old.map(f => f.slice(root.length + 1)).join(', ')}`);
}
console.log(wrong.length ? wrong.join('\n') : `${blips.length} blips, ${blips.filter(b => b[0].startsWith('blip_')).length} with their name, ${columns} x ${rows} pictures`);
process.exit(wrong.length ? 1 : 0);
