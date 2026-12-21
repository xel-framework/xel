/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Puts XEL in a FasterMP server's folder, or updates it there.
//   node tools/install.mjs <server folder> [--keep-stock] [--template]
//
// - Files you changed are never written over: the new version is put beside yours
//   as `<file>.new`, and the list is printed at the end, again at each run until the .new file is gone.
// - A file is yours when it is neither what this installer last wrote nor what XEL had there in any release
//   (tools/releases.json): so a server set up by hand or from the pack is updated the same way.
// - The platform's own resources that fight with a roleplay server (save, car, peds),
//   and its chat, which xel_chat replaces, are switched off (`autostart = false`),
//   unless you say --keep-stock.
// - --template also copies xel_template, the example for script authors.
import { cpSync, existsSync, lstatSync, mkdirSync, readFileSync, readdirSync, rmSync, statSync, symlinkSync, writeFileSync } from 'node:fs';
import { dirname, join, relative, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { fingerprint, short } from './fingerprint.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const args = process.argv.slice(2);
const folder = args.find(a => !a.startsWith('--'));
const stop = text => { console.error(text); process.exit(1); };
if (!folder) stop('Say where your server is: node tools/install.mjs C:\\my-server');
const server = resolve(folder);
const target = join(server, 'resources');
if (!existsSync(target)) stop(`No resources folder in ${server}. Run \`sixm-server init\` there first, or give the folder that has server.toml.`);

const STOCK_OFF = {
  save: 'it puts players and their looks back itself, against XEL',
  car: '/car gives anyone a free car',
  peds: 'F3 gives anyone cars and looks',
  chat: 'xel_chat takes its place',
};

const print = file => fingerprint(readFileSync(file));
const walk = dir => readdirSync(dir).flatMap(n => { const p = join(dir, n); return statSync(p).isDirectory() ? walk(p) : [p]; });

const recordFile = join(server, 'xel-installed.json');
const record = existsSync(recordFile) ? JSON.parse(readFileSync(recordFile, 'utf8')) : { files: {} };
const versionOf = file => existsSync(file) ? readFileSync(file, 'utf8').match(/^version = "([^"]+)"/m)?.[1] : undefined;
const version = versionOf(join(root, 'resources/xel_core/resource.toml')), before = versionOf(join(target, 'xel_core/resource.toml'));
// What each file was in the releases of XEL. A test gives a list of its own.
const releases = JSON.parse(readFileSync(process.env.XEL_RELEASES ?? join(root, 'tools/releases.json'), 'utf8')).files;
const untouched = (key, there) => record.files[key] === there || (releases[key] ?? '').split(' ').includes(short(there));
const names = readdirSync(join(root, 'resources')).filter(n => n.startsWith('xel_') && (n !== 'xel_template' || args.includes('--template')));

let added = 0, updated = 0;
const kept = [], waiting = [], files = {};
for (const name of names) {
  for (const from of walk(join(root, 'resources', name))) {
    const key = relative(join(root, 'resources'), from).replaceAll('\\', '/');
    const to = join(target, key);
    const ours = print(from);
    files[key] = ours;
    if (!existsSync(to)) {
      mkdirSync(dirname(to), { recursive: true });
      cpSync(from, to);
      added++;
      continue;
    }
    const there = print(to);
    if (there === ours) {
      rmSync(to + '.new', { force: true }); // taken over since
      continue;
    }
    if (untouched(key, there)) {
      cpSync(from, to);
      rmSync(to + '.new', { force: true });
      updated++;
    } else if (record.files[key] === ours) {
      if (existsSync(to + '.new')) waiting.push(key); // yours, and nothing new from us, but the last one still waits
    } else {
      cpSync(from, to + '.new');
      kept.push(key);
    }
  }
}
writeFileSync(recordFile, JSON.stringify({ version, files }, null, 1) + '\n');

// The small resources that bring what lies on the ground to the games are folders of xel_ground, which writes in them. The
// server looks for resources beside it, so each has a link there.
const slots = join(target, 'xel_ground/slots');
for (const n of existsSync(slots) ? readdirSync(slots) : []) {
  const link = join(target, `xel_ground_${n}`);
  try {
    if (!lstatSync(link, { throwIfNoEntry: false })) symlinkSync(resolve(slots, n), link, 'junction');
  } catch (e) {
    console.log(`No link ${link} (${e.code}): what is dropped has no object on the ground.`);
  }
}

const off = [];
if (!args.includes('--keep-stock')) {
  for (const name of Object.keys(STOCK_OFF)) {
    const file = join(target, name, 'resource.toml');
    if (!existsSync(file)) continue;
    const text = readFileSync(file, 'utf8');
    if (/^\s*autostart\s*=\s*false/m.test(text)) continue;
    // Before any [table]: a key after one would belong to it.
    const line = 'autostart = false # switched off by XEL\n';
    const bare = text.replace(/^\s*autostart\s*=.*\r?\n?/m, '');
    const at = bare.search(/^\s*\[/m);
    writeFileSync(file, at < 0 ? bare.replace(/\n?$/, '\n') + line : bare.slice(0, at) + line + bare.slice(at));
    off.push(name);
  }
}

console.log(`XEL ${version}${before && before !== version ? `, from ${before},` : ''} in ${target}: ${added} files added, ${updated} updated.`);
for (const name of off) console.log(`Switched off ${name}: ${STOCK_OFF[name]}.`);
if (!existsSync(join(target, 'weapons'))) console.log('The `weapons` resource of the platform is missing: weapon items won\'t work without it.');
// Settings may differ from ours; the rest is code, made to go together.
const isSettings = key => /^[^/]+\/(config\.luau|config\/|config\.lua$|locales\/)/.test(key);
const settings = kept.filter(isSettings), code = [...kept, ...waiting].filter(k => !isSettings(k));
if (settings.length) {
  console.log('\nYou changed these settings, so yours stay. Compare each with the .new file beside it, then delete the .new:');
  for (const key of settings) console.log('  ' + key);
}
const late = waiting.filter(isSettings);
if (late.length) {
  console.log('\nStill waiting from an earlier update: take over what is new in the .new file, then delete it:');
  for (const key of late) console.log('  ' + key);
}
if (code.length) {
  console.log(`\nWARNING: these are not settings but code, and they aren't those of XEL ${version}. Yours stay, with ours beside as .new,`);
  console.log('but XEL may not work with code of two versions. Put your changes into the new ones, or, if you never meant to');
  console.log('change them, replace each file by its .new:');
  for (const key of code) console.log('  ' + key);
  process.exitCode = 2;
}
const way = join(target, 'waypoint/server.luau');
if (existsSync(way) && /travel="all"|player="all"/.test(readFileSync(way, 'utf8'))) {
  console.log('\nThe platform\'s `waypoint` resource lets EVERY player teleport with /tp. For roleplay, open');
  console.log('resources/waypoint/server.luau and set: local access = {travel="admin", share="off", player="admin"}');
}
console.log('\nNow start the server. If it is running, type in its console: refresh, then');
for (const name of off) console.log('  stop ' + name);
console.log('  ' + names.map(n => 'ensure ' + n).join('\n  '));
console.log('To load a new version of one that runs: restart xel_core (in the server\'s own window, not in the game).');
