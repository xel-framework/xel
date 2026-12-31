/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Which server suites a change needs. The CI runs none of them on a pull request (only the fast `scripts` job): the author
// runs those of what the change touches, locally, before merging. The server job runs all of them (FULL) on main, on a
// release and by hand. The table below says it; `tests/ci-suites.test.mjs` tests it.
//   node tools/ci-suites.mjs --full                 every suite, as for a release
//   node tools/ci-suites.mjs --base origin/dev-server  the suites of what changed since that branch
//   node tools/ci-suites.mjs <file> <file>...       the suites of those files
//   add --run to run them here (needs SERVER_PROGRAM, SERVER_RESOURCES, LUAU and TESTCLIENT in the environment) and get a summary
// It prints the suites and why. In GitHub Actions it also writes `suites=<names>` to $GITHUB_OUTPUT: empty when the
// pull request changes nothing a server suite covers (documentation, pictures), and the server job is then skipped.
import { execFileSync, spawnSync } from 'node:child_process';
import { appendFileSync, existsSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');

// The shared base: the core, the known attacks, every resource together.
export const BASE = ['core', 'attacks', 'evening'];
// The full run, in this order: the base, then each small resource.
export const FULL = [...BASE, 'id', 'radio', 'report', 'keys', 'repair', 'fuel', 'fuel_game', 'fishing', 'delivery', 'seats', 'cuffs', 'bills',
  'jail', 'taxi', 'rope', 'guns', 'gunparts', 'garage', 'street', 'ground', 'bag', 'bag_layer', 'jobmenu', 'dev', 'ads', 'dice', 'bug', 'jobcenter',
  'robbery', 'dispatch', 'phone', 'phone_lines', 'phone_keep', 'farm', 'farm_templates', 'farm_templates_more', 'grow', 'lab', 'grow_use', 'grow_sellers', 'grow_street', 'casino', 'mechanic',
  'school', 'dealer', 'fleet', 'trunk', 'wallet', 'doors', 'down', 'carry', 'meals', 'housing', 'pockets', 'start'];
// What is safe when nothing says better.
export const SAFE = ['core', 'attacks'];

// Each resource and the server suites that start it. A resource missing here counts as unknown (core and attacks).
export const RESOURCES = {
  xel_ads: ['ads'],
  xel_bag: ['bag', 'bag_layer', 'dev'],
  xel_banking: ['core'],
  xel_bills: ['bills', 'jobmenu'],
  xel_bug: ['bug'],
  xel_casino: ['casino'],
  xel_catch: ['fishing'],
  xel_character: ['evening'],
  xel_chat: ['core', 'ads', 'bug', 'dice', 'radio', 'report', 'jobcenter'],
  xel_clothing: ['evening'],
  xel_decor: ['core'],
  xel_delivery: ['delivery'],
  xel_doors: ['doors'],
  xel_dev: ['dev'],
  xel_dev_list: ['dev'],
  xel_dev_tests: ['dev'],
  xel_dice: ['dice', 'bug'],
  xel_emotes: ['bag', 'bag_layer', 'carry', 'dev'],
  xel_farm: ['farm', 'farm_templates', 'farm_templates_more'],
  xel_fishing: ['fishing', 'jobcenter'],
  xel_fuel: ['fuel', 'fuel_game', 'bug'],
  xel_garage: ['garage', 'street', 'core', 'dealer', 'fleet'],
  xel_ground: ['core', 'ground'],
  xel_grow: ['grow', 'lab', 'grow_use', 'grow_sellers', 'grow_street'],
  xel_gunparts: ['gunparts'],
  xel_housing: ['housing', 'doors'],
  xel_id: ['id'],
  xel_jail: ['jail'],
  xel_jobcenter: ['jobcenter'],
  // Jobs, handcuffs, /putin, the job menu: every suite of a job's actions.
  xel_jobs: ['core', 'attacks', 'seats', 'cuffs', 'rope', 'jail', 'jobmenu', 'taxi', 'radio', 'robbery', 'fleet', 'jobcenter', 'dispatch'],
  xel_keys: ['keys', 'street', 'fuel', 'fleet', 'trunk'],
  xel_landmarks: ['core'],
  xel_loading: ['core', 'start'],
  xel_mechanic: ['mechanic'],
  xel_phone: ['phone', 'phone_lines', 'phone_keep', 'ads', 'garage', 'taxi', 'dispatch'],
  xel_radio: ['radio'],
  xel_repair: ['repair', 'mechanic'],
  xel_report: ['report'],
  xel_robbery: ['robbery'],
  xel_rope: ['rope'],
  xel_carry: ['carry'],
  xel_school: ['school'],
  xel_shops: ['core', 'dealer', 'robbery', 'guns', 'grow_sellers', 'phone', 'phone_lines'],
  xel_society: ['core', 'farm'],
  xel_tattoos: [], // pictures only: the client and page tests
  xel_streetwear: [], // pictures only: the client and page tests
  xel_taxi: ['taxi', 'jobmenu'],
  xel_template: ['core'],
  xel_trunk: ['trunk'],
  xel_wheel: ['pockets'],
  xel_images: ['pockets'],
  xel_vitals: ['core'],
};

// Files under tests/ that aren't suites, and the suites that use them.
export const TEST_FILES = {
  'tests/cars.mjs': ['ads', 'bills', 'casino', 'dealer', 'dice', 'fleet', 'carry', 'fuel', 'fuel_game', 'garage', 'street', 'grow', 'grow_sellers', 'grow_street', 'jobmenu', 'keys', 'lab',
    'mechanic', 'phone', 'phone_lines', 'phone_keep', 'repair', 'rope', 'school', 'taxi', 'trunk'],
  'tests/casino_odds.luau': ['casino'],
  'tests/farm.mjs': ['farm', 'farm_templates', 'farm_templates_more'],
};

// Suites under tests/ that the server job doesn't run: the `scripts` job runs them, or they need a browser.
export const NOT_SERVER = ['client', 'emotes', 'page', 'ci-suites', 'install'];

// What everything depends on: a change here runs everything.
const EVERYTHING = [
  /^resources\/xel_core\//,
  /^tests\/client\//, // the test player
  /^tests\/server\.json$/, // the server they all run on
  /^tests\/harness\.mjs$/,
  /^tests\/lib\//,
  /^\.github\//,
  /^tools\/(ci-suites|sdk|files|defaults|names|blips|emotes|parts|clothes)\.mjs$/, // this file, and those that write files the resources load
];
// What no server suite looks at.
const NOTHING = [
  /\.(md|png|jpe?g|webp|gif|svg|ico|txt)$/i,
  /^docs\//,
  /^(LICENSE|NOTICE|\.gitignore|\.gitattributes|\.editorconfig)$/,
  /^package(-lock)?\.json$/, // the documentation site
  /^tools\/(check-docs|emotes-pick|loading-clip|bugs|model)\.mjs$/,
  /^tools\/(install|releases|fingerprint)\.mjs$/, /^tools\/releases\.json$/, // tests/install.test.mjs, in the scripts job
  /^tests\/[a-z_]+_cases\.luau$/, // tests/client.test.mjs, in the scripts job
];

// The plan for a list of changed files: { full, suites, why } where `why` holds one line per file.
export function plan(files, { exists = name => existsSync(join(root, 'tests', `${name}.test.mjs`)) } = {}) {
  const wanted = new Set(), why = [];
  let full = false;
  const add = (file, list, reason) => { for (const s of list) wanted.add(s); why.push(`${file}: ${reason}${list.length ? ` (${list.join(', ')})` : ''}`); };
  for (const raw of files) {
    const file = raw.replaceAll('\\', '/').trim();
    if (!file) continue;
    let m;
    if (NOTHING.some(r => r.test(file))) why.push(`${file}: no server suite looks at it`);
    else if (EVERYTHING.some(r => r.test(file))) { full = true; why.push(`${file}: shared by every resource, everything runs`); }
    else if ((m = file.match(/^resources\/(xel_[a-z0-9_]+)\//))) {
      const list = RESOURCES[m[1]];
      if (list) add(file, list, `its resource ${m[1]}`);
      else add(file, SAFE, `${m[1]} has no suites in tools/ci-suites.mjs, so the safe ones`);
    }
    else if ((m = file.match(/^tests\/([a-z0-9_-]+)\.test\.mjs$/))) {
      if (NOT_SERVER.includes(m[1])) why.push(`${file}: not a server suite`);
      else add(file, [m[1]], 'a suite');
    }
    else if (TEST_FILES[file]) add(file, TEST_FILES[file], 'used by suites');
    else add(file, SAFE, 'unknown, so the safe ones');
  }
  if (full) return { full: true, suites: [...FULL], why };
  // The base first and in its order, then the others in the order of the full run, then the rest by name.
  const order = name => { const i = FULL.indexOf(name); return i < 0 ? FULL.length : i; };
  const suites = [...wanted].filter(s => exists(s)).sort((a, b) => order(a) - order(b) || a.localeCompare(b));
  for (const s of wanted) if (!exists(s)) why.push(`tests/${s}.test.mjs doesn't exist (yet): left out`);
  return { full: false, suites, why };
}

// The arguments: --run to run the suites, then --full, or --base <branch>, or files.
export function parseArgs(args) {
  const rest = [...args];
  const run = rest.includes('--run');
  const list = rest.filter(a => a !== '--run');
  if (list[0] === '--full') return { run, mode: 'full' };
  if (list[0] === '--base') {
    if (!list[1] || list[1].startsWith('--')) throw new Error('--base needs a branch, such as origin/dev-server');
    return { run, mode: 'base', base: list[1] };
  }
  const bad = list.find(a => a.startsWith('--'));
  if (bad) throw new Error(`unknown option ${bad}`);
  return { run, mode: 'files', files: list };
}

// Runs the suites one after another, all of them even after a failure; returns [{ name, ok, seconds }].
function runSuites(names) {
  const missing = ['SERVER_PROGRAM', 'SERVER_RESOURCES', 'LUAU', 'TESTCLIENT'].filter(k => !process.env[k]);
  if (missing.length) console.log(`warning: ${missing.join(', ')} not set in the environment`);
  const results = [];
  for (const name of names) {
    console.log(`\n----------------------------------------------------------------- tests/${name}.test.mjs`);
    const t = Date.now();
    const r = spawnSync(process.execPath, [join(root, 'tests', `${name}.test.mjs`)], { cwd: root, stdio: 'inherit' });
    results.push({ name, ok: r.status === 0, seconds: Math.round((Date.now() - t) / 1000) });
  }
  console.log('\nSummary');
  for (const r of results) console.log(`${r.ok ? 'ok  ' : 'FAIL'} ${r.name} ${r.seconds}s`);
  const failed = results.filter(r => !r.ok);
  console.log(failed.length ? `\n${failed.length} failed: ${failed.map(r => r.name).join(' ')}` : `\nall ${results.length} passed`);
  if (failed.length && process.env.GITHUB_ACTIONS) console.log(`::error::${failed.length} suites failed: ${failed.map(r => r.name).join(' ')}`);
  return results;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  let opts;
  try { opts = parseArgs(process.argv.slice(2)); } catch (e) { console.error(e.message); process.exit(2); }
  let result;
  if (opts.mode === 'full') result = { full: true, suites: [...FULL], why: ['a full run: main, a release, or by hand'] };
  else if (opts.mode === 'base') {
    const out = execFileSync('git', ['diff', '--name-only', `${opts.base}...HEAD`], { cwd: root, encoding: 'utf8' });
    result = plan(out.split('\n'));
  } else result = plan(opts.files);
  console.log(result.why.join('\n'));
  console.log(result.suites.length ? `\nSuites to run${result.full ? ' (all of them)' : ''}: ${result.suites.join(' ')}` : '\nNo server suite to run.');
  if (opts.mode === 'base' && result.suites.length && !opts.run) console.log(`Run them before merging: node tools/ci-suites.mjs --run --base ${opts.base}`);
  if (process.env.GITHUB_OUTPUT) appendFileSync(process.env.GITHUB_OUTPUT, `suites=${result.suites.join(' ')}\n`);
  if (opts.run && result.suites.length && runSuites(result.suites).some(r => !r.ok)) process.exit(1);
}
