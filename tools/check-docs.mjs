/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Says what the documentation lacks or gets wrong:
//   - a function of the SDK, an event, a reason, a command, a setting or a type of
//     place that no page describes, or that a page describes and the code lacks
//   - a relative link to a file or a heading that isn't there
//   - a page missing from the site's menu
//   - a ```lua block that doesn't compile (needs LUAU_COMPILE=path/to/luau-compile)
//   - a source file (resources/, tools/, tests/) without the licence header, or a missing NOTICE
//   - a file above 1,000,000 bytes, or an old resources/xel_core/files.luau (tools/files.mjs --check)
//   node tools/check-docs.mjs
import { existsSync, mkdtempSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { spawnSync } from 'node:child_process';
import { tmpdir } from 'node:os';
import { dirname, join, relative, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const read = (...path) => readFileSync(join(root, ...path), 'utf8');
const name = file => relative(root, file).replaceAll('\\', '/');
const problems = [];
const problem = text => problems.push(text);

function walk(folder, end) {
  return readdirSync(join(root, folder), { withFileTypes: true }).flatMap(e => {
    if (e.name.startsWith('.') || e.name === 'node_modules' || e.name === 'target') return [];
    const path = folder === '.' ? e.name : `${folder}/${e.name}`;
    return e.isDirectory() ? walk(path, end) : path.endsWith(end) ? [path] : [];
  });
}

const pages = [
  ...readdirSync(root).filter(f => f.endsWith('.md')), ...walk('docs', '.md'), ...walk('resources', '.md'),
].map(f => f.replaceAll('\\', '/'));
const text = Object.fromEntries(pages.map(p => [p, read(p).replaceAll('\r\n', '\n')]));
const blocks = (page, language) =>
  [...text[page].matchAll(/^```(\w*)\n([\s\S]*?)^```$/gm)].filter(m => m[1] === language)
    .map(m => ({ code: m[2], line: text[page].slice(0, m.index).split('\n').length + 1 }));
const prose = page => text[page].replace(/^```[\s\S]*?^```$/gm, '');

// As GitHub names the link of a heading, and the site after it (docs/.vitepress/config.mts).
const slug = heading => heading.replace(/\[([^\]]*)\]\([^)]*\)/g, '$1').trim().toLowerCase()
  .replace(/[^\p{L}\p{N}\s_-]/gu, '').replace(/\s/g, '-');
const headings = page => {
  const seen = {};
  return [...prose(page).matchAll(/^#{1,6} (.+)$/gm)].map(m => {
    const s = slug(m[1]);
    seen[s] = (seen[s] ?? -1) + 1;
    return seen[s] ? `${s}-${seen[s]}` : s;
  });
};
const titles = page => [...prose(page).matchAll(/^#{2,3} (.+)$/gm)].map(m => m[1].replaceAll('`', ''));

// ---------------------------------------------------------------- functions

const sdk = read('resources/xel_core/sdk/xel.luau').replaceAll('\r\n', '\n');
const from = sdk.indexOf('\nif CLIENT then'), to = sdk.indexOf('\nend\n', from);
const sides = { shared: sdk.slice(0, from), client: sdk.slice(from, to), server: sdk.slice(to) };
const functionsIn = code => [
  ...[...code.matchAll(/^\s*function XEL\.([\w.]+)\(/gm)].map(m => `XEL.${m[1]}`),
  ...[...code.matchAll(/^XEL\.(\w+) = await$/gm)].map(m => `XEL.${m[1]}`),
  ...[...code.matchAll(/^function Player:(\w+)\(/gm)].map(m => `player:${m[1]}`),
];
const reference = pages.filter(p => p.startsWith('docs/xel_core/'));
// What AGENTS.md tells an assistant to call has to exist.
{
  const known = new Set(Object.values(sides).flatMap(functionsIn));
  const fields = new Set(['source', 'player']);
  for (const m of text['AGENTS.md'].matchAll(/\b(player:|XEL\.)((?:society\.|vehicles\.|zones\.)?\w+)(?=\()/g)) {
    if (!known.has(m[1] + m[2]) && !fields.has(m[2])) problem(`AGENTS.md names ${m[1] + m[2]}, which isn't in the SDK`);
  }
}
const signatures = list => new Set(list.flatMap(p => blocks(p, 'luau')).flatMap(b => [...b.code.matchAll(/^(XEL\.[\w.]+|player:\w+)\(/gm)].map(m => m[1])));
const places = {
  shared: ['docs/xel_core/shared/functions.md'],
  client: ['docs/xel_core/client/functions.md'],
  server: reference.filter(p => !p.includes('/client/') && !p.includes('/shared/')),
};
for (const side of Object.keys(places)) {
  const real = new Set(functionsIn(sides[side]));
  if (side !== 'shared' && real.size < 3) problem(`tools/check-docs.mjs: can't read the ${side} part of the SDK any more`);
  // XEL.on is one function for both sides, described on each.
  const shown = signatures(places[side]);
  for (const f of real) if (f !== 'XEL.on' && !shown.has(f)) problem(`${f} (${side}) has no entry in ${places[side].length === 1 ? places[side][0] : 'docs/xel_core/'}`);
  if (side !== 'shared' && !shown.has('XEL.on')) problem(`XEL.on has no entry for the ${side}`);
  for (const f of shown) if (f !== 'XEL.on' && !real.has(f)) problem(`${f} has an entry for the ${side}, but the SDK doesn't have it`);
}
const everything = new Set(Object.values(sides).flatMap(functionsIn));
const fields = new Set([...sdk.matchAll(/^\s*XEL\.(\w+) = /gm), ...sdk.slice(sdk.indexOf('XEL = {'), sdk.indexOf('\n}\n')).matchAll(/^\t(\w+) = /gm)].map(m => m[1]));
for (const page of pages) {
  for (const m of text[page].matchAll(/\bXEL\.((?:society|vehicles|zones)\.\w+|\w+)|\bplayer:(\w+)\(/g)) {
    if (m[2] ? !everything.has(`player:${m[2]}`) && !text[page].includes(`XEL.Player:${m[2]}`) : !everything.has(`XEL.${m[1]}`) && !fields.has(m[1])) {
      problem(`${page}: the SDK has no ${m[0].replace('(', '')}`);
    }
  }
}
for (const f of fields) if (!reference.some(p => text[p].includes(`XEL.${f}`))) problem(`XEL.${f} is described nowhere in docs/xel_core/`);

// ---------------------------------------------------------------- events

const fired = code => new Set([...code.matchAll(/\bfire\("(\w+)"/g), ...code.matchAll(/^\t\t\["xel:\w+"\] = "(\w+)",$/gm)].map(m => m[1]));
for (const side of ['client', 'server']) {
  const page = `docs/xel_core/${side}/events.md`;
  const real = fired(sides[side]), shown = titles(page).filter(t => /^[a-z]\w+$/.test(t));
  for (const e of real) if (!shown.includes(e)) problem(`the event ${e} (${side}) has no heading in ${page}`);
  for (const e of shown) if (!real.has(e)) problem(`${page}: no event is called ${e}`);
}

// ---------------------------------------------------------------- reasons

const server = walk('resources/xel_core/server', '.luau').map(f => read(f)).join('\n');
const code = /^[a-z]+(?:_[a-z]+)+$|^(?:offline|busy|database|failed|timeout|impounded)$/;
const reasons = new Set();
for (const m of (server + sides.server).matchAll(/(?:return nil, (?:\w+ or )?|return \w+ and .*?, \w+ or |false, |resolve\(nil, |or )"([^"]+)"/g)) if (code.test(m[1])) reasons.add(m[1]);
// Reasons of rows, requests and locals that only look like one.
for (const not of ['player_', 'xel_core']) reasons.delete(not);
const described = new Set([...text['docs/xel_core/reasons.md'].matchAll(/^\| `([a-z_]+)` \|/gm)].map(m => m[1]));
if (reasons.size < 30) problem("tools/check-docs.mjs: can't read the reasons of the core any more");
for (const r of reasons) if (!described.has(r)) problem(`the reason ${r} isn't in docs/xel_core/reasons.md`);
for (const r of described) if (!server.includes(`"${r}"`) && !sdk.includes(`"${r}"`)) problem(`docs/xel_core/reasons.md: nothing gives ${r}`);
for (const page of reference) {
  for (const m of text[page].matchAll(/^\*\*Reasons:\*\* (.+)$/gm)) {
    for (const r of m[1].matchAll(/`([a-z_]+)`/g)) if (!described.has(r[1])) problem(`${page}: ${r[1]} isn't in reasons.md`);
  }
}

// ---------------------------------------------------------------- settings

// Reads `Config = {...}` and `Config.x = {...}`: names of keys only.
function settings(luau) {
  const source = luau.replace(/--\[\[[\s\S]*?\]\]/g, '').replace(/"(?:[^"\\\n]|\\.)*"|--[^\n]*/g, s => (s.startsWith('--') ? '' : s));
  let at = 0;
  const space = () => { while (/\s/.test(source[at] ?? '')) at++; };
  const value = () => {
    space();
    if (source[at] === '{') return table();
    let depth = 0;
    const start = at;
    while (at < source.length && !(depth === 0 && /[,;}\n]/.test(source[at]))) {
      if (source[at] === '"') { at++; while (source[at] !== '"') at += source[at] === '\\' ? 2 : 1; }
      if (/[([]/.test(source[at])) depth++;
      if (/[)\]]/.test(source[at])) depth--;
      at++;
    }
    return source.slice(start, at).trim();
  };
  const table = () => {
    const out = {};
    let n = 0;
    at++;
    for (;;) {
      space();
      if (source[at] === '}' || at >= source.length) { at++; return out; }
      const key = /^(?:(\w+)|\["([^"]+)"\])\s*=\s*/.exec(source.slice(at));
      if (key) { at += key[0].length; out[key[1] ?? key[2]] = value(); } else out[++n] = value();
      space();
      if (/[,;]/.test(source[at] ?? '')) at++;
    }
  };
  const all = {};
  for (const m of source.matchAll(/^Config(?:\.(\w+))? = /gm)) {
    at = m.index + m[0].length;
    const v = value();
    if (m[1]) all[`Config.${m[1]}`] = v; else Object.assign(all, v);
  }
  return all;
}

// The tables an owner fills with their own names: the table is documented, not each line.
const FREE = /^(Config\.\w+|kinds|signs|insides|icons|decors|bench|back|takes|searches|gives|licences|armouries|start\.\w+|duty\.never|fleet\.jobs|jobless|people|characters\.spawn|characters\.scene\.at|\w+\.(items|accounts|call|down)|accounts|knives|companies|color|companyJob|\w+\.(chips|bets|pays|reels|parts|croupiers|buyWith|cashInto))$/;
// A list ({"a", "b"}) is one setting too.
const list = v => Object.keys(v).every(k => /^\d+$/.test(k));
function paths(values, before = '') {
  return Object.entries(values).flatMap(([key, v]) => {
    const path = before + key;
    return typeof v === 'object' && !FREE.test(path) && Object.keys(v).length && !list(v) ? paths(v, path + '.') : [path];
  });
}
// What the page reads of the theme, whether or not the file has a line for it.
const pageScript = read('resources/xel_core/ui/main.js');
const theme = new Set([...pageScript.matchAll(/\btheme\.(\w+)/g), ...pageScript.matchAll(/\bpick\('(accent|surface|text)'\)/g)].map(m => 'theme.' + m[1]));
if (theme.size < 5) problem("tools/check-docs.mjs: can't read the theme of the page any more");
const MORE = { 'resources/xel_core/config/config.luau': [...theme, 'characters.spawn'] };
const mentions = (page, path) => prose(page).includes(`\`${path}\``) || titles(page).includes(path);

const configs = [
  ...walk('resources/xel_core/config', '.luau').map(f => [f, reference.filter(p => p.includes('/configuration/') || p.endsWith('/places.md'))]),
  ...readdirSync(join(root, 'resources')).filter(r => r !== 'xel_core').flatMap(r =>
    ['config.luau', 'server_config.luau', 'vehicles.luau'].filter(f => existsSync(join(root, 'resources', r, f)))
      .map(f => [`resources/${r}/${f}`, [`docs/addons/${r}.md`]])),
];
for (const [file, where] of configs) {
  const keys = [...new Set([...paths(settings(read(file))), ...(MORE[file] ?? [])])];
  if (!keys.length) problem(`tools/check-docs.mjs: can't read ${file}`);
  for (const key of keys) {
    if (!where.some(p => text[p] !== undefined && mentions(p, key))) problem(`the setting ${key} of ${file} isn't in ${where.length === 1 ? where[0] : 'docs/xel_core/configuration/'}`);
  }
}

// The pictures a menu can name.
const icons = read('resources/xel_core/ui/icons.js');
for (const m of icons.slice(0, icons.indexOf('\n};')).matchAll(/^  (\w+): '/gm)) {
  if (!text['docs/xel_core/interface.md'].includes('`' + m[1] + '`')) problem(`the icon ${m[1]} isn't in docs/xel_core/interface.md`);
}

// Every `icon = "x"` in a script is a picture that exists: one of the core's (`icons.js`), one of the resource's own
// (`ui/icons.js`), or a map icon (`blip_...`).
{
  const names = (source) => [...source.matchAll(/^ {2}(\w+): [\['"]/gm)].map(m => m[1]);
  const core = new Set(names(icons));
  for (const file of walk('resources', '.luau')) {
    const own = file.split('/').slice(0, 2).join('/') + '/ui/icons.js';
    const known = new Set([...core, ...(existsSync(join(root, own)) ? names(read(own)) : [])]);
    for (const m of read(file).matchAll(/(?<![.\w])icon\s*=\s*"(\w+)"/g)) {
      if (!known.has(m[1]) && !m[1].startsWith('blip_')) problem(`${file}: icon "${m[1]}" is not in resources/xel_core/ui/icons.js`);
    }
  }
}

// ---------------------------------------------------------------- commands and types of place

const scripts = walk('resources', '.luau').filter(f => !f.endsWith('/xel.luau')).map(f => [f, read(f)]);
for (const [file, luau] of scripts) {
  const resource = file.split('/')[1];
  const config = existsSync(join(root, 'resources', resource, 'config.luau')) ? settings(read('resources', resource, 'config.luau')) : {};
  const own = resource === 'xel_core' ? 'docs/xel_core/commands.md' : `docs/addons/${resource}.md`;
  for (const m of luau.matchAll(/\b(?:XEL\.registerCommand|register_command|staff)\((?:"(\w+)"|Config\.([\w.]+))/g)) {
    const command = m[1] ?? m[2].split('.').reduce((v, k) => v?.[k], config)?.replaceAll('"', '');
    if (!titles(own).includes('/' + command)) problem(`the command /${command} has no heading in ${own}`);
  }
  for (const m of luau.matchAll(/\b(?:XEL\.registerPlaceType|Core\.places\.register)\(\s*"(\w+)"/g)) {
    const page = resource === 'xel_template' ? own : 'docs/xel_core/places.md';
    if (!new RegExp('^\\| \\[?`' + m[1] + '`', 'm').test(text[page]) && !text[page].includes('`' + m[1] + '`')) problem(`the type of place ${m[1]} isn't in ${page}`);
  }
}

// ---------------------------------------------------------------- links

let links = 0;
for (const page of pages) {
  const clean = prose(page).replace(/`[^`\n]*`/g, '``');
  for (const m of clean.matchAll(/\]\(([^)\s]+)\)/g)) {
    const link = m[1];
    if (/^[a-z]+:/.test(link)) continue;
    links++;
    const [path, anchor] = link.split('#');
    const file = path ? resolve(root, dirname(page), decodeURI(path)) : join(root, page);
    if (!existsSync(file)) { problem(`${page}: the link ${link} leads nowhere`); continue; }
    if (page.startsWith('docs/') && !name(file).startsWith('docs/')) problem(`${page}: ${link} leaves docs/, so the site can't follow it`);
    if (anchor && !statSync(file).isDirectory() && !headings(name(file)).includes(decodeURI(anchor))) problem(`${page}: ${name(file)} has no heading #${anchor}`);
  }
}

// ---------------------------------------------------------------- the site's menu

const menu = read('docs/.vitepress/config.mts');
for (const page of pages.filter(p => p.startsWith('docs/'))) {
  const address = page.slice(4, -3).replace(/index$/, '');
  if (!menu.includes(`link: '${address}'`)) problem(`${page} isn't in the menu of docs/.vitepress/config.mts`);
}

// ---------------------------------------------------------------- examples

const compiler = process.env.LUAU_COMPILE;
const examples = pages.flatMap(page => blocks(page, 'lua').map(b => ({ page, ...b })));
if (compiler) {
  const dir = mkdtempSync(join(tmpdir(), 'xeldocs-'));
  const files = examples.map((e, i) => {
    const file = join(dir, `${i}.luau`);
    writeFileSync(file, e.code);
    return file;
  });
  for (const [i, file] of files.entries()) {
    const r = spawnSync(compiler, ['--null', file], { encoding: 'utf8' });
    if (r.error) { problem(`LUAU_COMPILE: ${r.error.message}`); break; }
    if (r.status) {
      const why = (r.stdout + r.stderr).match(/\((\d+),\d+\): (.+)/);
      problem(`${examples[i].page}:${examples[i].line + Number(why?.[1] ?? 1) - 1}: doesn't compile: ${why?.[2] ?? r.stderr.trim()}`);
    }
  }
  rmSync(dir, { recursive: true, force: true });
} else console.log('LUAU_COMPILE is not set: the examples were not compiled.');

// ---------------------------------------------------------------- the licence header

// Every source file says where it comes from and under what licence, in its comment syntax; a new file must too.
{
  const WORD = 'LGPL-3.0-or-later';
  for (const [folder, ends] of [['resources', ['.luau', '.lua', '.js', '.css', '.html']], ['tools', ['.mjs']], ['tests', ['.mjs', '.luau']]]) {
    for (const end of ends) {
      for (const file of walk(folder, end)) {
        const top = read(file).split('\n').slice(0, 3).join('\n');
        if (!top.includes('github.com/xel-framework/xel') || !top.includes(WORD)) problem(`${file}: no licence header in its first lines (see NOTICE)`);
      }
    }
  }
  if (!existsSync(join(root, 'NOTICE'))) problem('NOTICE is missing');
}

// ---------------------------------------------------------------- the files themselves

{
  const r = spawnSync(process.execPath, [join(root, 'tools/files.mjs'), '--check'], { encoding: 'utf8' });
  if (r.status) for (const line of r.stdout.trim().split('\n')) problem(`tools/files.mjs: ${line}`);
}

// ----------------------------------------------------------------

for (const p of [...new Set(problems)]) console.log(p);
console.log(problems.length
  ? `\n${new Set(problems).size} problems`
  : `the documentation is complete: ${pages.length} pages, ${everything.size} functions, ${reasons.size} reasons, ${links} links, ${examples.length} examples${compiler ? ' that compile' : ''}`);
process.exit(problems.length ? 1 : 0);
