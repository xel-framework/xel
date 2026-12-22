/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Which server suites a pull request runs (tools/ci-suites.mjs). Needs nothing but Node.js.
// `node tests/ci-suites.test.mjs`
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { BASE, FULL, NOT_SERVER, RESOURCES, SAFE, TEST_FILES, parseArgs, plan } from '../tools/ci-suites.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const suites = readdirSync(join(root, 'tests')).filter(f => f.endsWith('.test.mjs')).map(f => f.slice(0, -'.test.mjs'.length));
let failed = 0;
const test = (name, fn) => {
  try { fn(); console.log(`ok   ${name}`); } catch (e) { failed++; console.log(`FAIL ${name}\n${e.stack}`); }
};
const all = () => true;

test('documentation, markdown and pictures only: no server suite', () => {
  const r = plan(['docs/xel_core/interaction.md', 'README.md', 'CHANGELOG.md', 'docs/public/blips.webp', 'resources/xel_grow/README.md', 'docs/.vitepress/config.mjs', 'package.json']);
  assert.deepEqual(r, { ...r, full: false, suites: [] });
});

test('a small resource runs its own suites, not the base', () => {
  assert.deepEqual(plan(['resources/xel_dice/server.luau'], { exists: all }).suites, ['dice', 'bug']);
  assert.deepEqual(plan(['resources/xel_bag/client.luau'], { exists: all }).suites, ['bag', 'bag_layer', 'dev']);
  assert.deepEqual(plan(['resources/xel_robbery/config.luau'], { exists: all }).suites, ['robbery']);
});

test('a resource with several suites runs each, those not written yet left out', () => {
  assert.deepEqual(plan(['resources/xel_grow/server.luau'], { exists: all }).suites, ['grow', 'lab', 'grow_use', 'smoke']);
  const r = plan(['resources/xel_grow/server.luau'], { exists: s => s !== 'grow_use' });
  assert.deepEqual(r.suites, ['grow', 'lab', 'smoke']);
  assert.ok(r.why.some(l => l.includes('grow_use')));
});

test('jobs and handcuffs run every suite of a job\'s actions', () => {
  const r = plan(['resources/xel_jobs/cuffs.luau'], { exists: all }).suites;
  for (const s of ['core', 'attacks', 'seats', 'rope', 'jail', 'jobmenu', 'taxi']) assert.ok(r.includes(s), s);
  assert.ok(!r.includes('evening'));
});

test('the core, the SDK, the test player, the harness, the workflow and the tools that write runtime files: everything', () => {
  for (const f of ['resources/xel_core/server.luau', 'resources/xel_core/sdk/xel.luau', 'tests/client/src/main.rs', 'tests/client/Cargo.lock',
    'tests/server.json', 'tests/harness.mjs', 'tests/lib/x.mjs', '.github/workflows/test.yml', 'tools/ci-suites.mjs', 'tools/sdk.mjs', 'tools/files.mjs']) {
    const r = plan([f, 'resources/xel_dice/server.luau']);
    assert.equal(r.full, true, f);
    assert.deepEqual(r.suites, FULL, f);
  }
});

test('unknown files and resources run core and attacks', () => {
  assert.deepEqual(plan(['something/new.luau'], { exists: all }).suites, SAFE);
  assert.deepEqual(plan(['resources/xel_brand_new/server.luau'], { exists: all }).suites, SAFE);
  assert.deepEqual(plan(['tools/unheard-of.mjs'], { exists: all }).suites, SAFE);
  assert.deepEqual(plan(['tools/install.mjs', 'tools/releases.json'], { exists: all }).suites, []); // tests/install.test.mjs, in the scripts job
});

test('a changed suite runs itself; scripts-job suites and client cases run nothing on the server', () => {
  assert.deepEqual(plan(['tests/taxi.test.mjs'], { exists: all }).suites, ['taxi']);
  assert.deepEqual(plan(['tests/client.test.mjs', 'tests/emotes.test.mjs', 'tests/seats_cases.luau', 'tests/ci-suites.test.mjs'], { exists: all }).suites, []);
  assert.deepEqual(plan(['tests/casino_odds.luau'], { exists: all }).suites, ['casino']);
});

test('the base keeps its order, then the full run\'s, then the rest by name; Windows paths too', () => {
  const r = plan(['resources\\xel_chat\\server.luau', 'resources/xel_farm/a.luau', 'resources/xel_ads/a.luau'], { exists: all });
  assert.deepEqual(r.suites, ['core', 'radio', 'report', 'ads', 'dice', 'bug', 'jobcenter', 'farm', 'farm_templates', 'farm_templates_more']);
  assert.deepEqual(plan(['tests/farm.mjs'], { exists: all }).suites, ['farm', 'farm_templates', 'farm_templates_more'], 'what they share');
});

test('the table names only suites that exist and leaves out the scripts job\'s', () => {
  const named = new Set([...FULL, ...SAFE, ...BASE, ...Object.values(RESOURCES).flat(), ...Object.values(TEST_FILES).flat()]);
  for (const s of named) {
    assert.ok(suites.includes(s), `tests/${s}.test.mjs`);
    assert.ok(!NOT_SERVER.includes(s), s);
  }
});

test('the server of the suites is the release that the test player is built for', () => {
  const server = JSON.parse(readFileSync(join(root, 'tests/server.json'), 'utf8'));
  const rev = readFileSync(join(root, 'tests/client/Cargo.toml'), 'utf8').match(/larp-net = .*rev = "([0-9a-f]{40})"/)?.[1];
  assert.equal(server.rev, rev, 'rev in tests/server.json and in tests/client/Cargo.toml');
  assert.ok(server.url.includes(`/download/${server.release}/`), 'the url is of another release');
  assert.match(server.sha256, /^[0-9a-f]{64}$/);
});

test('every server suite is reached by something', () => {
  const named = new Set([...FULL, ...Object.values(RESOURCES).flat(), ...Object.values(TEST_FILES).flat()]);
  for (const s of suites) if (!NOT_SERVER.includes(s) && s !== 'sdk') assert.ok(named.has(s), `tests/${s}.test.mjs is run by nothing`);
});

test('the full run holds every server suite, the nine that used to run only on pull requests included', () => {
  for (const s of ['farm', 'grow', 'lab', 'grow_use', 'casino', 'mechanic', 'school', 'dealer', 'fleet']) assert.ok(FULL.includes(s), s);
  assert.equal(new Set(FULL).size, FULL.length, 'no suite twice');
  for (const s of suites) if (!NOT_SERVER.includes(s) && s !== 'sdk') assert.ok(FULL.includes(s), `${s} is not in FULL`);
});

test('arguments: --full, --base, files, --run in any place, and the mistakes', () => {
  assert.deepEqual(parseArgs(['--full']), { run: false, mode: 'full' });
  assert.deepEqual(parseArgs(['--run', '--full']), { run: true, mode: 'full' });
  assert.deepEqual(parseArgs(['--base', 'origin/dev-server', '--run']), { run: true, mode: 'base', base: 'origin/dev-server' });
  assert.deepEqual(parseArgs(['--run', '--base', 'origin/main']), { run: true, mode: 'base', base: 'origin/main' });
  assert.deepEqual(parseArgs(['a.luau', 'b.luau']), { run: false, mode: 'files', files: ['a.luau', 'b.luau'] });
  assert.deepEqual(parseArgs(['--run', 'tests/taxi.test.mjs']), { run: true, mode: 'files', files: ['tests/taxi.test.mjs'] });
  assert.throws(() => parseArgs(['--base']), /needs a branch/);
  assert.throws(() => parseArgs(['--base', '--run']), /needs a branch/);
  assert.throws(() => parseArgs(['--ful']), /unknown option/);
});

if (failed) { console.log(`\n${failed} failed`); process.exit(1); }
console.log('\nall passed');
