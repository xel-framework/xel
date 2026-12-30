/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Writes versions.json: the version of XEL and of each resource. Servers read the one on `main` to know whether
// something newer is out (resources/xel_core/server/versions.luau).
//   node tools/versions.mjs            writes it
//   node tools/versions.mjs --check    only says whether it is old (exit code 1)
import { readFileSync, writeFileSync, readdirSync, existsSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..'), file = join(root, 'versions.json');
const resources = {};
for (const name of readdirSync(join(root, 'resources')).sort()) {
  const toml = join(root, 'resources', name, 'resource.toml');
  if (!existsSync(toml)) continue;
  const version = readFileSync(toml, 'utf8').match(/^version\s*=\s*"(\d+\.\d+\.\d+)"/m)?.[1];
  if (!version) { console.log(`${name}: no version like 1.2.3 in resource.toml`); process.exit(1); }
  resources[name] = version;
}
const xel = readFileSync(join(root, 'resources/xel_core/sdk/xel.luau'), 'utf8').match(/^local VERSION = "(.+)"/m)[1];
if (resources.xel_core !== xel) { console.log(`xel_core is ${resources.xel_core}, the SDK says ${xel}`); process.exit(1); }
const text = JSON.stringify({ xel, resources }, null, 2) + '\n';
const same = existsSync(file) && readFileSync(file, 'utf8') === text;
if (!same && !process.argv.includes('--check')) writeFileSync(file, text);
console.log(same ? 'versions.json is up to date' : process.argv.includes('--check') ? 'versions.json is old. Run: node tools/versions.mjs' : 'written: versions.json');
process.exit(!same && process.argv.includes('--check') ? 1 : 0);
