/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Runs a real server with the framework on it, and players who join it over
// the network. Nothing is faked but the game itself: the tests play its part.
import { spawn, execFileSync } from 'node:child_process';
import { cpSync, mkdtempSync, rmSync, appendFileSync, existsSync, writeFileSync, readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createInterface } from 'node:readline';

export const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const exe = process.platform === 'win32' ? '.exe' : '';
const serverExe = process.env.SERVER_PROGRAM;
const stock = process.env.SERVER_RESOURCES;
const clientExe = process.env.TESTCLIENT || join(root, 'tests/client/target/release/testclient' + exe);
if (!serverExe || !stock) {
  console.error('Set SERVER_PROGRAM to the program of a server and SERVER_RESOURCES to its resources folder (see docs/dev/testing.md).');
  process.exit(2);
}
if (!existsSync(clientExe)) {
  console.error('Build the test player first: cargo build --release in tests/client');
  process.exit(2);
}

// With XEL_TEST_POSTGRES (a superuser's address, without a database name) every server
// of the tests gets a PostgreSQL database of its own instead of a SQLite file.
const postgres = process.env.XEL_TEST_POSTGRES;
const psql = (base, sql) => execFileSync(process.env.PSQL || 'psql', [`${postgres}/${base}`, '-AtqX', '-v', 'ON_ERROR_STOP=1', '-c', sql], { encoding: 'utf8' });
let bases = 0;

export const quoted = v => `'${String(v).replaceAll("'", "''")}'`;
export const sleep = ms => new Promise(r => setTimeout(r, ms));

export async function until(what, check, ms = 8000) {
  const end = Date.now() + ms;
  for (;;) {
    const v = await check();
    if (v) return v;
    if (Date.now() > end) throw new Error('waited in vain for: ' + what);
    await sleep(20);
  }
}

// Put before the config of xel_jobs by the suites whose test players answer XEL's own way into and out of a seat: a server
// that seats people itself (`seat_put`) doesn't then. tests/cuffs.test.mjs has that way.
export const OWN_SEATS = 'seat_put, seat_leave = false, false\n';

export class Server {
  constructor({ ours, stocks = ['chat', 'weapons'], config = '', files = {}, ambient = false } = {}) {
    this.dir = mkdtempSync(join(tmpdir(), 'xeltest-'));
    this.ambient = ambient; // the game's people and traffic: the platform follows the game's shop robberies only with them
    this.lines = [];
    this.players = [];
    const to = join(this.dir, 'resources');
    for (const name of ours) cpSync(join(root, 'resources', name), join(to, name), { recursive: true });
    for (const name of stocks) cpSync(join(stock, name), join(to, name), { recursive: true });
    for (const [file, change] of Object.entries(files)) {
      writeFileSync(join(to, file), change(readFileSync(join(to, file), 'utf8')));
    }
    // /logout at once and no wait before playing again, unless a test sets its own.
    const quick = ours[0] === 'xel_core' ? 'Config.characters.logoutSeconds = 0\nConfig.characters.fightSeconds = 0\nConfig.characters.switchSeconds = 0\n' : '';
    appendFileSync(join(to, ours[0], 'config/config.luau'), '\n' + quick + config + '\n');
    if (postgres) {
      this.base = `xt_${process.pid}_${++bases}`;
      psql('postgres', `CREATE DATABASE ${this.base}`);
      writeFileSync(join(this.dir, 'server.toml'), `[database]\nurl = "${postgres}/${this.base}"\n`);
    }
  }
  async start() {
    this.lines.length = 0;
    this.process = spawn(serverExe, ['--who', 'home', '--no-open-port', ...(this.ambient ? [] : ['--no-ambient']), '--bind', '127.0.0.1:0'], { cwd: this.dir, stdio: ['pipe', 'pipe', 'pipe'] });
    this.process.stdin.on('error', () => {}); // an order to a server that was just killed
    const read = stream => createInterface({ input: stream }).on('line', l => {
      this.lines.push(l);
      if (process.env.VERBOSE) console.log('   |', l);
    });
    read(this.process.stdout);
    read(this.process.stderr);
    const hello = await this.line(/sixm-server on (\S+)/);
    this.address = hello[1].replace('0.0.0.0', '127.0.0.1');
    return this;
  }
  // A line that has come, or will.
  line(pattern, ms = 10000, from = 0) {
    return until(String(pattern), () => {
      for (const l of this.lines.slice(from)) {
        const m = l.match(pattern);
        if (m) return m;
      }
    }, ms);
  }
  // A console command, and the first line of what it answers with.
  async run(command, pattern) {
    const from = this.lines.length;
    this.process.stdin.write(command + '\n');
    return pattern ? this.line(pattern, 8000, from) : sleep(60);
  }
  errors() {
    return this.lines.filter(l => /\] error|error in |error:|GAVE UP|CAN'T SAVE|stopped the resource|didn't start|not started/i.test(l));
  }
  async join(name, at = [0, 0, 10], key) {
    const p = new Player(this, name, key);
    this.players.push(p);
    await p.connected;
    p.move(at);
    return p;
  }
  // What a resource saved, without the server: {get(sql), all(sql), run(sql)}. `run` changes it, only while the server is
  // off or the resource doesn't look. Values go in the SQL with quoted().
  async disk(resource = 'xel_core') {
    if (this.base) {
      const all = sql => JSON.parse(psql(this.base, `SET search_path TO res_${resource}; SELECT coalesce(json_agg(t), '[]') FROM (${sql}) t`));
      return { all, get: sql => all(sql)[0], run: sql => psql(this.base, `SET search_path TO res_${resource}; ${sql}`), close() {} };
    }
    const { DatabaseSync } = await import('node:sqlite');
    const db = new DatabaseSync(`${this.dir}/data/db/${resource}.db`, { readOnly: true });
    return { all: sql => db.prepare(sql).all(), get: sql => db.prepare(sql).get(), run: sql => { const own = new DatabaseSync(`${this.dir}/data/db/${resource}.db`); try { own.exec(sql); } finally { own.close(); } }, close: () => db.close() };
  }
  // Stops the framework as a server shutting down does, then the server.
  async stop() {
    await this.run('stop xel_core', /xel_core stopped/);
    await sleep(500);
    await this.crash();
  }
  async crash() {
    const gone = new Promise(r => this.process.once('exit', r));
    this.process.kill('SIGKILL');
    await gone;
    for (const p of this.players) p.kill();
    this.players.length = 0;
  }
  async remove() {
    for (const p of this.players) p.kill();
    if (this.process.exitCode === null && this.process.signalCode === null) await this.crash();
    await sleep(200);
    if (this.base) {
      const roles = psql('postgres', `SELECT quote_ident(rolname) FROM pg_roles WHERE rolname LIKE '${this.base}.%'`).split('\n').filter(Boolean);
      psql('postgres', `DROP DATABASE ${this.base} WITH (FORCE)`);
      for (const role of roles) psql('postgres', `DROP ROLE ${role}`);
    }
    rmSync(this.dir, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 });
  }
}

export class Player {
  constructor(server, name, key) {
    this.server = server;
    this.name = name;
    this.events = [];
    const keyFile = join(server.dir, (key || name) + '.key');
    this.process = spawn(clientExe, [server.address, name, keyFile], { stdio: ['pipe', 'pipe', 'inherit'] });
    this.process.stdin.on('error', () => {});
    this.connected = new Promise((yes, no) => {
      createInterface({ input: this.process.stdout }).on('line', l => {
        const e = JSON.parse(l);
        if (e.event === 'connected') { this.id = e.id; yes(this); }
        else if (e.event === 'gone') { this.gone = e.why; no(new Error(e.why)); }
        else this.take(e);
      });
      this.process.once('exit', () => no(new Error('the test player ended')));
    });
    this.connected.catch(() => {});
    this.ui = {};
    this.objects = new Map();
  }
  order(o) { this.process.stdin.write(JSON.stringify(o) + '\n'); }
  emit(name, ...args) { this.order({ do: 'emit', name, args }); }
  move(at) { this.at = at; this.order({ do: 'pos', at }); }
  say(line) { this.order({ do: 'command', line }); }
  // Keeps what the client scripts would.
  take(e) {
    this.events.push(e);
    if (e.event === 'object') this.objects.set(e.id, e);
    if (e.event === 'removed') this.objects.delete(e.id);
    if (e.event !== 'script') return;
    const [a, b] = e.args;
    if (e.name === 'xel:client:load') this.data = a, this.shared = b;
    else if (e.name === 'xel:client:shared' && this.shared) this.shared[a] = b;
    else if (e.name === 'xel:client:update' && this.data) this.data[a] = b;
    else if (e.name === 'xel:client:unload') this.data = null;
    else if (e.name === 'xel:client:characters') this.characters = a.open ? a : null;
    else if (e.name === 'xel:client:inventory') this.inventory = a.open ? a : null;
    else if (e.name === 'xel:ui:menu') this.ui = { kind: 'menu', id: a, def: b };
    else if (e.name === 'xel:ui:dialog') this.ui = { kind: 'dialog', id: a, def: b };
    else if (e.name === 'xel:client:places') this.places = Array.isArray(a) ? a : [];
    else if (e.name === 'xel:client:spawn') this.emit('xel:spawned', a?.id);
    else if (e.name === 'xel:body:clearStreet' && e.args[2]) this.emit('xel:street:cleared', e.args[2], this.street ?? 0);
    // What a game does; `stays` is one that doesn't.
    else if (e.name === 'xel:body:getOut' && !this.stays) this.order({ do: 'seat', object: 0 });
    else if (e.name === 'xel:body:lift') setTimeout(() => this.order({ do: 'respawned' }), 200);
    // Let up: the game has them on their feet. Until then the platform tells the server of no new death.
    else if (e.name === 'xel:body:revive') setTimeout(() => this.order({ do: 'respawned' }), 50);
  }
  // An event that came after this call (or after `from`).
  next(name, check = () => true, ms = 8000, from = this.events.length) {
    return until(`${this.name} to get ${name}`, () => this.events.slice(from).find(e => (e.name || e.event) === name && check(e.args ?? e)), ms);
  }
  notices(from = 0) {
    return this.events.slice(from).filter(e => e.name === 'xel:ui:notify' || e.name === 'chat:add' || e.event === 'notice').map(e => e.text || e.args[0].text);
  }
  async told(pattern, from = 0, ms = 8000) {
    return until(`${this.name} to be told ${pattern}`, () => this.notices(from).find(t => pattern.test(t)), ms);
  }
  async hello() {
    this.emit('xel:hello:player', false);
    await until(this.name + "'s characters", () => this.characters || this.data);
  }
  async create(first, last, extra = {}) {
    this.emit('xel:char:create', { firstname: first, lastname: last, dob: '1990-05-17', sex: 'm', nationality: 'American', model: 'casual', ...extra });
    await until(`${first} to be loaded`, () => this.data);
    return this;
  }
  async select(index = 0) {
    this.emit('xel:char:select', this.characters.list[index].citizenid);
    await until('the character', () => this.data);
    return this;
  }
  // Answers the menu or form on screen.
  async choose(label) {
    const ui = await until(`${this.name} to get a menu with ${label}`, () => this.ui.kind === 'menu' && this.ui.def.items.some(i => new RegExp(label, 'i').test(i.label)) && this.ui);
    const index = ui.def.items.findIndex(i => new RegExp(label, 'i').test(i.label)) + 1;
    this.ui = {};
    this.emit('xel:ui:result', ui.id, index);
    return ui;
  }
  async fill(values) {
    const ui = await until(`${this.name} to get a form`, () => this.ui.kind === 'dialog' && this.ui);
    this.ui = {};
    this.emit('xel:ui:result', ui.id, values);
    return ui;
  }
  // Leaves a menu: one step back, for one that says another came before, or all of them at once.
  async back(title) {
    const ui = await until(`${this.name} to get the menu ${title ?? ''}`, () => this.ui.kind === 'menu' && (!title || this.ui.def.title === title) && this.ui);
    if (ui.def.back !== true) throw new Error(`no way back from "${ui.def.title}"`);
    this.ui = {};
    this.emit('xel:ui:result', ui.id, 'back');
    return until(`${this.name} to be back`, () => this.ui.kind === 'menu' && this.ui);
  }
  async shut() {
    const ui = await until(`${this.name} to get a menu`, () => this.ui.kind === 'menu' && this.ui);
    this.ui = {};
    this.emit('xel:ui:result', ui.id, false);
    await sleep(500);
    if (this.ui.id) throw new Error(`"${this.ui.def.title}" came back after "${ui.def.title}" was closed`);
  }
  leave() {
    this.order({ do: 'close' });
    return until(this.name + ' to be gone', () => this.process.exitCode !== null);
  }
  kill() { if (this.process.exitCode === null) this.process.kill(); }
}

let failed = 0, passed = 0;
const only = process.argv[2];
export async function test(name, fn) {
  if (only && !name.toLowerCase().includes(only.toLowerCase())) return;
  const began = Date.now();
  try {
    await fn();
    passed++;
    console.log(`ok    ${name} (${Date.now() - began} ms)`);
  } catch (e) {
    failed++;
    console.log(`FAIL  ${name}\n      ${e.stack.split('\n').slice(0, 4).join('\n      ')}`);
  }
}
export function finish() {
  console.log(`\n${passed} passed, ${failed} failed`);
  process.exit(failed ? 1 : 0);
}
export { writeFileSync, join };
