/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// tools/install.mjs: a first install, and updates of servers set up with it, by hand, or from the pack. No server runs.
// `node tests/install.test.mjs`. The updates from real releases need their git tags; without them (a shallow copy) a
// made-up older release stands in.
import { execFileSync, spawnSync } from 'node:child_process';
import { cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { fingerprint, short } from '../tools/fingerprint.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const tmp = mkdtempSync(join(tmpdir(), 'xel-install-'));
let failed = 0, passed = 0;
const test = (name, fn) => {
  try { fn(); passed++; console.log('ok    ' + name); } catch (e) { failed++; console.log(`FAIL  ${name}\n      ${e.message}`); }
};
const same = (a, b, what) => { if (a !== b) throw new Error(`${what}: ${a} instead of ${b}`); };
const server = name => { const d = join(tmp, name); mkdirSync(join(d, 'resources'), { recursive: true }); return d; };
const install = (dir, env = {}) => {
  const r = spawnSync(process.execPath, [join(root, 'tools/install.mjs'), dir], { encoding: 'utf8', env: { ...process.env, ...env } });
  return { code: r.status, text: r.stdout + r.stderr };
};
const read = (dir, key) => readFileSync(join(dir, 'resources', key), 'utf8');
const write = (dir, key, text) => writeFileSync(join(dir, 'resources', key), text);
const ours = key => readFileSync(join(root, 'resources', key), 'utf8').replaceAll('\r\n', '\n');
const isNew = (dir, key) => existsSync(join(dir, 'resources', key + '.new'));
const CODE = 'xel_core/server/money.luau', SETTINGS = 'xel_core/config/config.luau';
const version = ours('xel_core/resource.toml').match(/^version = "([^"]+)"/m)[1];

test('a first install, then the same again: nothing to do', () => {
  const d = server('first');
  same(install(d).code, 0, 'exit');
  same(read(d, CODE), readFileSync(join(root, 'resources', CODE), 'utf8'), 'a file');
  const again = install(d);
  same(again.code, 0, 'exit');
  if (!/: 0 files added, 0 updated\./.test(again.text)) throw new Error(again.text);
});

test('settings that were changed stay, listed until their .new is gone', () => {
  const d = server('settings');
  install(d);
  const mine = ours(SETTINGS) + '\n-- mine\n';
  write(d, SETTINGS, mine);
  // As if the installer had put an older one there.
  const record = JSON.parse(readFileSync(join(d, 'xel-installed.json'), 'utf8'));
  record.files[SETTINGS] = 'an older one';
  writeFileSync(join(d, 'xel-installed.json'), JSON.stringify(record));
  const first = install(d);
  same(first.code, 0, 'exit');
  same(read(d, SETTINGS), mine, 'the settings');
  if (!isNew(d, SETTINGS) || !first.text.includes('You changed these settings')) throw new Error(first.text);
  if (!install(d).text.includes('Still waiting')) throw new Error('forgotten at the second run');
  rmSync(join(d, 'resources', SETTINGS + '.new'));
  if (install(d).text.includes('Still waiting')) throw new Error('told again once it is gone');
});

test('put there by hand, never changed: updated; changed code: a warning, and never written over', () => {
  const d = server('hand');
  const old = '-- as an older release had it\n';
  cpSync(join(root, 'resources/xel_core'), join(d, 'resources/xel_core'), { recursive: true });
  write(d, CODE, old.replaceAll('\n', '\r\n')); // Windows line ends change nothing
  write(d, 'xel_core/server/util.luau', '-- somebody\'s own\n');
  const list = join(tmp, 'releases.json');
  writeFileSync(list, JSON.stringify({ files: { [CODE]: 'ffffffffffffffff ' + short(fingerprint(Buffer.from(old))) } }));
  const r = install(d, { XEL_RELEASES: list });
  same(read(d, CODE).replaceAll('\r\n', '\n'), ours(CODE), 'the untouched file');
  same(isNew(d, CODE), false, 'a .new beside it');
  same(read(d, 'xel_core/server/util.luau'), '-- somebody\'s own\n', 'the changed file');
  same(r.code, 2, 'exit');
  if (!/WARNING[^]*util\.luau/.test(r.text)) throw new Error(r.text);
});

// Real releases, where their tags are here.
const tags = (() => { try { return execFileSync('git', ['tag', '--list', 'v1.*'], { cwd: root, encoding: 'utf8' }).split('\n').filter(Boolean); } catch { return []; } })()
  .filter(t => t !== 'v' + version);
if (!tags.length) console.log('--    updates from real releases: no git tags here, left out');
for (const tag of tags) {
  test(`${tag} put there by hand or from the pack, one setting changed: all of it is this version after`, () => {
    const d = server(tag);
    const tar = join(tmp, tag + '.tar');
    execFileSync('git', ['archive', '-o', tar, tag, 'resources'], { cwd: root });
    execFileSync('tar', ['-xf', tag + '.tar', '-C', tag], { cwd: tmp });
    rmSync(join(d, 'resources/xel_template'), { recursive: true, force: true });
    const mine = read(d, SETTINGS) + '\n-- mine\n';
    write(d, SETTINGS, mine);
    const r = install(d);
    same(r.code, 0, 'exit: ' + r.text.slice(0, 1500));
    same(read(d, SETTINGS), mine, 'the settings');
    const walk = (dir, at = '') => readdirSync(join(dir, at), { withFileTypes: true }).flatMap(e => e.isDirectory() ? walk(dir, at + e.name + '/') : [at + e.name]);
    const wrong = walk(join(root, 'resources')).filter(k => k.startsWith('xel_') && !k.startsWith('xel_template/') && k !== SETTINGS
      && fingerprint(readFileSync(join(d, 'resources', k))) !== fingerprint(readFileSync(join(root, 'resources', k))));
    same(wrong.join(' '), '', 'files of another version');
  });
}

test('tools/releases.json has every release before this one', () => {
  const { versions } = JSON.parse(readFileSync(join(root, 'tools/releases.json'), 'utf8'));
  const missing = tags.map(t => t.slice(1)).filter(v => !versions.includes(v));
  same(missing.join(' '), '', 'missing: run node tools/releases.mjs');
});

rmSync(tmp, { recursive: true, force: true });
console.log(`\n${passed} passed, ${failed} failed`);
process.exit(failed ? 1 : 0);
