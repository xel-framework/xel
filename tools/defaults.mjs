/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Writes server/defaults.luau from config/config.luau, so that an owner's older config
// is filled in with what came since.   --check: only says whether it is up to date.
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const core = join(dirname(fileURLToPath(import.meta.url)), '../resources/xel_core');
const config = readFileSync(join(core, 'config/config.luau'), 'utf8').replace(/\r/g, '');
const file = join(core, 'server/defaults.luau');
const now = readFileSync(file, 'utf8').replace(/\r/g, '');
const body = config.slice(config.indexOf('Config = {'))
  .replace(/[ \t]*--[^\n]*/g, '').replace('Config = {', 'Defaults = {').trim();
// A name twice: the second one silently wins, and the first setting does nothing.
const names = [...body.matchAll(/^\t(\w+) = /gm)].map(m => m[1]);
const twice = names.filter((n, i) => names.indexOf(n) !== i);
if (twice.length) { console.log(`config.luau has ${twice.join(', ')} twice`); process.exit(1); }
const start = now.indexOf('local Defaults = {'), end = now.indexOf('\nlocal function fill');
const next = (now.slice(0, start) + 'local ' + body + '\n' + now.slice(end)).replace(/\n\s*\n+(?=\t)/g, '\n');
if (next === now) console.log('defaults.luau is up to date');
else if (process.argv.includes('--check')) { console.log('defaults.luau is old. Run: node tools/defaults.mjs'); process.exit(1); }
else { writeFileSync(file, next); console.log('defaults.luau written'); }
