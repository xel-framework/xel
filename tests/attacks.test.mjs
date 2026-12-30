/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Every way in that was once found open, kept shut. `node tests/attacks.test.mjs [part of a name]`
// Each of these worked against an earlier version.
import { mkdirSync, writeFileSync, copyFileSync, readFileSync } from 'node:fs';
import { Server, test, finish, until, sleep, root, quoted } from './harness.mjs';

// A server, with a resource of the test's own beside the framework's if `probe` is given.
async function boot({ config = '', ours = ['xel_core'], stocks, probe, files } = {}) {
  const s = new Server({ ours, stocks, files, config: 'Config.debug = true\n' + config });
  if (probe) {
    const d = s.dir + '/resources/zz_probe';
    mkdirSync(d);
    copyFileSync(root + '/resources/xel_core/sdk/xel.luau', d + '/xel.luau');
    writeFileSync(d + '/resource.toml', 'server_scripts = ["xel.luau", "probe.luau"]\n');
    writeFileSync(d + '/probe.luau', probe);
  }
  await s.start();
  await s.line(/XEL .* ready/);
  await sleep(200);
  return s;
}
async function play(s, name, at = [0, 0, 10]) {
  const p = await s.join(name, at);
  await p.hello();
  await p.create(name[0].toUpperCase() + name.slice(1), 'Dale');
  return p;
}
async function back(s, name, at = [0, 0, 10]) {
  const p = await s.join(name, at);
  await p.hello();
  if (!p.data) await p.select(0);
  return p;
}
const on = (options, fn) => async () => {
  const s = await boot(options);
  try { await fn(s); } finally { await s.remove(); }
};
const same = (a, b, what) => { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`${what}: ${JSON.stringify(a)} instead of ${JSON.stringify(b)}`); };

await test('coming back before the old connection has timed out', on({}, async s => {
  const ann = await play(s, 'ann');
  const who = ann.data.citizenid;
  const again = await s.join('ann'); // the same key: takes over the number, nobody is told
  const from = again.events.length;
  again.say('/givecash me 1');
  await again.told(/Choose a character first/, from);
  await again.hello();
  await again.select(0);
  same(again.data.citizenid, who, 'character');
}));

await test('searched, then gone: the pockets close, nothing exists twice', on({ ours: ['xel_core', 'xel_jobs'], config: 'Config.forgetSeconds = 1' }, async s => {
  const cop = await play(s, 'cop');
  const bob = await play(s, 'bob', [1, 0, 10]);
  await s.run(`setjob ${cop.id} police 4`, /police/);
  cop.say('/duty');
  await until('duty', () => cop.data.job.onDuty);
  await s.run(`giveitem ${bob.id} pistol 1`, /pistol/);
  const from = cop.events.length;
  cop.say(`/search ${bob.id}`);
  await bob.fill({}); // free: asked first
  const bar = await cop.next('xel:ui:progress', () => true, 5000, from);
  await sleep(4100);
  cop.emit('xel:ui:result', bar.args[0], true);
  const gun = await until('his pockets', () => cop.inventory?.other?.items.find(i => i.name === 'pistol'));
  await bob.leave();
  await until('the pockets to close', () => cop.inventory === null);
  cop.emit('xel:inv:move', 'other', gun.slot, 'player', 28, 1);
  await sleep(400);
  same(cop.data.items.pistol, undefined, 'the pistol');
}));

const STASH = `XEL.registerCommand("stash", { playersOnly = true, args = { { name = "id", type = "string" } } }, function(ctx, args)
	local ok, why = ctx.player:openStash(args.id, { label = "Locker", slots = 5 })
	if not ok then ctx.reply("no: " .. why) end
end)
XEL.registerCommand("mark", { args = { { name = "id", type = "string" } } }, function(ctx, args)
	XEL.call("inventory.add", args.id, "scrap", 1, { stolen = true, serial = "S1" })
end)`;

await test('a stash left open shows nothing more from afar, and what scripts keep on things stays here', on({ probe: STASH }, async s => {
  const ann = await play(s, 'ann');
  await s.run('mark locker-7', undefined);
  ann.say('/stash locker-7');
  const thing = await until('the locker', () => ann.inventory?.other?.items[0]);
  if (JSON.stringify(ann.inventory).includes('locker-7')) throw new Error('its name is sent');
  same(thing.metadata, { serial: 'S1' }, 'what is sent of it');
  ann.move([30, 0, 10]);
  await until('closed by itself', () => ann.inventory === null, 3000);
}));

await test('someone\'s pockets, from afar or from another world', on({ probe: STASH }, async s => {
  const ann = await play(s, 'ann'), bob = await play(s, 'bob', [50, 0, 10]);
  let from = ann.events.length;
  ann.say('/stash player:' + bob.data.citizenid);
  await ann.told(/too_far/, from);
  bob.move([2, 0, 10]);
  // His step and her question come over two connections, in any order.
  await until('his pockets', async () => { ann.say('/stash player:' + bob.data.citizenid); await sleep(300); return ann.inventory?.other; });
  if (JSON.stringify(ann.inventory.other.id).includes(bob.data.citizenid)) throw new Error('his citizen ID is sent');
  bob.move([60, 0, 10]);
  await until('closed', () => ann.inventory === null, 3000);
}));

await test('cuffed with the pockets open', on({ probe: 'XEL.registerCommand("tie", {}, function(ctx) for _, p in XEL.getPlayers() do p:setMeta("cuffed", true) end end)' }, async s => {
  const ann = await play(s, 'ann');
  ann.emit('xel:inv:open');
  await until('open', () => ann.inventory);
  await s.run('tie');
  await until('closed', () => ann.inventory === null, 3000);
}));

await test('a copy of a weapon in the database is found, and the real one stays', on({ probe: STASH }, async s => {
  let ann = await play(s, 'ann');
  await s.run(`giveitem ${ann.id} pistol 1`, /\+1 pistol/);
  const id = ann.data.citizenid;
  await until('it is saved', async () => { const d = await s.disk(); try { return d.get(`SELECT items FROM xel_inventories WHERE id = 'player:${id}'`)?.items.includes('pistol'); } finally { d.close(); } });
  await s.stop();
  const db = await s.disk();
  const gun = JSON.parse(db.get(`SELECT items FROM xel_inventories WHERE id = ${quoted('player:' + id)}`).items).find(i => i.name === 'pistol');
  if (!gun.uid) {
    db.close();
    throw new Error('it has no number');
  }
  db.run(`INSERT INTO xel_inventories(id, items, updated_at) VALUES('locker', ${quoted(JSON.stringify([{ ...gun, slot: 1 }, { name: 'rope', count: 2, slot: 2 }]))}, 1)`);
  db.close();
  await s.start();
  await s.line(/XEL .* ready/);
  ann = await back(s, 'ann');
  ann.say('/stash locker');
  await until('the locker', () => ann.inventory?.other);
  same(ann.inventory.other.items.map(i => i.name), ['rope'], 'in the locker');
  same(ann.data.items.pistol, 1, 'hers');
  await s.line(/a copy of pistol .* was taken away/);
}));

await test('killed at any instant of dropping and picking up: never more than there was', on({}, async s => {
  const ann = await play(s, 'ann'), bob = await play(s, 'bob', [1, 0, 10]);
  await s.run(`giveitem ${ann.id} pistol 1`, /\+1 pistol/);
  for (const p of [ann, bob]) p.emit('xel:inv:open');
  const piles = p => p.events.findLast(e => e.name === 'xel:client:drops')?.args[0] ?? [];
  const slot = p => p.inventory?.player.items.find(i => i.name === 'pistol')?.slot;
  await until('the pistol', () => slot(ann));
  const till = Date.now() + 1500 + Math.random() * 1500;
  for (let [a, b] = [ann, bob]; Date.now() < till; [a, b] = [b, a]) {
    a.emit('xel:inv:drop', slot(a), 1);
    b.emit('xel:drop:take', (await until('the pile', () => piles(b)[0])).id);
    await until('picked up', () => slot(b) && !piles(b).length);
    await sleep(410);
  }
  await s.crash();
  const d = await s.disk();
  const n = d.all('SELECT items FROM xel_inventories').flatMap(r => JSON.parse(r.items)).filter(i => i.name === 'pistol').length;
  d.close();
  if (n > 1) throw new Error(n + ' pistols');
}));

await test('deleting one character and choosing another in the same breath', on({}, async s => {
  const ann = await play(s, 'ann');
  ann.say('/logout');
  await until('the list', () => ann.characters && !ann.data);
  await sleep(1100);
  await ann.create('Two', 'Dale');
  ann.say('/logout');
  await until('two', () => ann.characters?.list.length === 2 && !ann.data);
  const [one, two] = ann.characters.list;
  ann.emit('xel:char:delete', two.citizenid);
  ann.emit('xel:char:select', one.citizenid);
  ann.emit('xel:char:select', two.citizenid);
  await until('one left', () => ann.characters?.list.length === 1 || ann.data);
  await sleep(500);
  if (ann.data && ann.characters) throw new Error('playing with the list open');
  if (ann.data?.citizenid === two.citizenid) throw new Error('plays a deleted character');
}));

await test('/logout is no way out: it takes standing still, then a wait before playing again', on({ config: 'Config.characters.logoutSeconds = 2\nConfig.characters.switchSeconds = 3' }, async s => {
  const ann = await play(s, 'ann');
  const id = ann.data.citizenid;
  ann.say('/logout');
  const bar = await ann.next('xel:ui:progress', () => true, 5000, 0);
  await sleep(1000);
  if (!ann.data || ann.characters?.list?.length) throw new Error('out before the time was up');
  await sleep(1100);
  ann.emit('xel:ui:result', bar.args[0], true); // the bar filled, standing still
  await until('the list', () => ann.characters && !ann.data);
  ann.emit('xel:char:select', id);
  await sleep(1000);
  if (ann.data) throw new Error('playing again before switchSeconds');
  await sleep(2500);
  ann.emit('xel:char:select', id);
  await until('playing again', () => ann.data?.citizenid === id);
}));

// Open in 1.1.0: a word, or a game that says it is in story mode, ended an arrest.
await test('handcuffs: no /logout, no story mode; staff take them off from anywhere, and alone they come off', on({
  ours: ['xel_core', 'xel_jobs', 'xel_chat'],
  files: { 'xel_jobs/config.luau': t => t + '\nConfig.cuffs.alone = { minutes = 0.05, metres = 60 }\n' },
}, async s => {
  const cop = await play(s, 'cop', [0, 0, 10]), bob = await play(s, 'bob', [1, 0, 10]), ann = await play(s, 'ann', [900, 0, 10]);
  await s.run(`setjob ${cop.id} police 0`, /police/i); await sleep(300);
  if (!cop.data.job.onDuty) { cop.say('/duty'); await until('on duty', () => cop.data.job.onDuty); }
  await s.run(`giveitem ${cop.id} handcuffs 1`, /./);
  const cuff = async () => { cop.say(`/cuff ${bob.id}`); await until('in handcuffs', () => bob.data.metadata.cuffed === true); };
  const gone = from => s.lines.slice(from).some(l => l.includes(`#${bob.id} is in zone 1`));
  await cuff();
  let from = bob.events.length;
  bob.say('/logout');
  await bob.told(/hands cuffed/, from);
  if (!bob.data) throw new Error('left an arrest');
  let line = s.lines.length;
  bob.emit('sixm:mode', true);
  await sleep(6500); // longer than `alone`: the officer is beside them
  if (gone(line)) throw new Error('vanished in handcuffs');
  same(bob.data.metadata.cuffed, true, 'in handcuffs beside the officer');
  // A player far away can't; staff can. Then the story mode they asked for.
  from = ann.events.length;
  ann.say(`/uncuff ${bob.id}`);
  await ann.told(/./, from);
  same(bob.data.metadata.cuffed, true, 'after a player tried');
  await s.run(`setgroup ${ann.id} mod`, /group mod/);
  ann.say(`/uncuff ${bob.id}`);
  await until('free', () => !bob.data.metadata.cuffed);
  await until('in story mode at last', () => gone(line), 5000);
  bob.emit('sixm:mode', false);
  await sleep(500);
  // The officer walks off: after a while they come off by themselves.
  await cuff();
  from = bob.events.length;
  cop.move([300, 0, 10]);
  await bob.told(/out of the handcuffs/, from, 14000);
  await until('free again', () => !bob.data.metadata.cuffed);
}));

// In 1.1.0 the police emptied anyone's pockets without a word, and its armoury never ran dry.
await test('a search: no without a yes, unless in handcuffs or down', on({
  ours: ['xel_core', 'xel_jobs'],
  files: { 'xel_jobs/config.luau': t => t + '\nConfig.search.ms, Config.search.pause = 300, 0\n' },
}, async s => {
  const cop = await play(s, 'cop', [0, 0, 10]), bob = await play(s, 'bob', [1, 0, 10]);
  await s.run(`setjob ${cop.id} police 0`, /police/i); await sleep(300);
  if (!cop.data.job.onDuty) { cop.say('/duty'); await until('on duty', () => cop.data.job.onDuty); }
  await s.run(`giveitem ${cop.id} handcuffs 1`, /./);
  const search = () => { const from = cop.events.length; cop.say(`/search ${bob.id}`); return from; };
  const opened = async from => {
    const bar = await cop.next('xel:ui:progress', () => true, 5000, from);
    await sleep(350);
    cop.emit('xel:ui:result', bar.args[0], true);
    await until('the pockets', () => cop.inventory?.other);
    cop.emit('xel:inv:close'); cop.inventory = null;
  };
  const shut = from => { if (cop.inventory?.other || cop.events.slice(from).some(e => e.name === 'xel:ui:progress')) throw new Error('searched all the same'); };
  // No.
  let from = search();
  await bob.fill(null);
  await cop.told(/won't be searched/, from);
  shut(from);
  // Yes.
  from = search();
  await bob.fill({});
  await opened(from);
  // Yes, then gone too far.
  from = search();
  await until('the question', () => bob.ui.kind === 'dialog');
  bob.move([40, 0, 10]); await sleep(200);
  await bob.fill({});
  await cop.told(/stand next to them/, from);
  shut(from);
  bob.move([1, 0, 10]); await sleep(200);
  // In handcuffs: nobody asks. Freed during the bar: it ends there.
  cop.say(`/cuff ${bob.id}`); await until('in handcuffs', () => bob.data.metadata.cuffed === true);
  bob.ui = {};
  from = search();
  await opened(from);
  if (bob.ui.kind === 'dialog') throw new Error('asked in handcuffs');
  from = search();
  const bar = await cop.next('xel:ui:progress', () => true, 5000, from);
  await s.run(`setgroup ${bob.id} user`, /./);
  cop.say(`/uncuff ${bob.id}`); await until('free', () => !bob.data.metadata.cuffed);
  await sleep(350);
  cop.emit('xel:ui:result', bar.args[0], true);
  await cop.told(/Stopped/, from);
  if (cop.inventory?.other) throw new Error('searched once free');
  // On the ground.
  bob.order({ do: 'died', weapon: '362c337e' });
  await until('down', () => bob.data.metadata.isDead === true);
  bob.ui = {};
  from = search();
  await opened(from);
  if (bob.ui.kind === 'dialog') throw new Error('asked on the ground');
}));

await test('the armoury: so much in some hours, whoever leaves, restarts or changes job; the ambulance as before', on({
  ours: ['xel_core', 'xel_jobs'],
  files: { 'xel_jobs/config.luau': t => t + '\nConfig.armouries.police.limit = { hours = 0.01, times = 2 }\nConfig.duty.pause = 0\n' },
}, async s => {
  const ann = await play(s, 'ann', [0, 0, 10]);
  await s.run(`setgroup ${ann.id} admin`, /admin/);
  let from = ann.events.length;
  ann.say('/place add armoury station Armoury');
  await ann.told(/^place \d+:/, from);
  const duty = async (job, grade) => {
    await s.run(`setjob ${ann.id} ${job} ${grade}`, new RegExp(job, 'i')); await sleep(300);
    if (!ann.data.job.onDuty) { ann.say('/duty'); await until('on duty', () => ann.data.job.onDuty); }
  };
  const open = async () => {
    ann.ui = {};
    await sleep(1200); // one thing a second at most
    ann.emit('xel:place:use', (await until('the armoury', () => ann.places.find(p => p.type === 'armoury'))).id);
    // The police's list is long: which sort first.
    await until('a menu', () => ann.ui.kind === 'menu' && ann.ui.def.items.some(i => /Radio|^Equipment$/i.test(i.label)));
    if (ann.ui.def.items.some(i => i.label === 'Equipment')) await ann.choose('^Equipment$');
    return until('its menu', () => ann.ui.kind === 'menu' && ann.ui.def.items.some(i => /Radio/i.test(i.label)));
  };
  const line = () => ann.ui.def.items.find(i => /^Radio/i.test(i.label));
  const shut = () => { ann.emit('xel:ui:result', ann.ui.id, false); ann.ui = {}; };
  // Out of the police's: one step back to the sorts, then out.
  const out = async () => {
    if (ann.ui.def.title === 'Equipment') {
      const sorts = (await ann.back('Equipment')).def.items.map(i => i.label).join();
      if (sorts !== 'Equipment,Weapons,Rounds') throw new Error('the sorts: ' + sorts);
    }
    shut();
  };
  const take = async () => {
    await open();
    if (line().disabled) throw new Error('no more: ' + line().description);
    await ann.choose('^Radio');
    await until('a radio', () => ann.data.items.radio === 1);
    await until('the menu again', () => ann.ui.kind === 'menu');
    await out();
    await s.run(`removeitem ${ann.id} radio 1`, /radio/i); // put away
    await until('none', () => !ann.data.items.radio);
  };
  await duty('police', 0);
  await take();
  const first = Date.now();
  await take();
  const none = async what => { await open(); if (!line().disabled || !/share/.test(line().description)) throw new Error(`${what}: ${JSON.stringify(line())}`); await out(); };
  await none('a third');
  await s.run('restart xel_jobs', /xel_jobs/); await sleep(1500);
  await duty('police', 0);
  await none('after a restart');
  await duty('ambulance', 0);
  for (let i = 0; i < 3; i++) await take();
  await duty('police', 0);
  await none('after another job');
  await sleep(Math.max(0, 37500 - (Date.now() - first)));
  await take();
}));

await test('starting money only once for each place in the list', on({ config: 'Config.characters.slots = 1' }, async s => {
  const ann = await play(s, 'ann');
  same(ann.data.money.cash, 500, 'first');
  ann.say('/logout');
  await until('the list', () => ann.characters && !ann.data);
  ann.emit('xel:char:delete', ann.characters.list[0].citizenid);
  await until('an empty list', () => Object.keys(ann.characters.list).length === 0);
  await sleep(1100);
  await ann.create('Two', 'Dale');
  same(ann.data.money.cash + ann.data.money.bank, 0, 'second');
}));

await test('an admin who no longer is one has no rights left, at once', on({}, async s => {
  const ann = await play(s, 'ann');
  await s.run('admin add ann', /is an admin/);
  ann.say('/addmoney me bank 5');
  await until('as admin', () => ann.data.money.bank === 2505);
  await s.run('admin remove ann', /no admin now/);
  const from = ann.events.length;
  ann.say('/addmoney me bank 1000000');
  await ann.told(/not allowed/, from);
  same(ann.data.money.bank, 2505, 'bank');
}));

await test('a mistake in the config takes nobody\'s job away for good', on({}, async s => {
  let ann = await play(s, 'ann');
  await s.run(`setjob ${ann.id} police 3`, /job police/);
  await until('police', () => ann.data.job.name === 'police');
  await s.stop();
  const file = s.dir + '/resources/xel_core/config/jobs.luau', good = readFileSync(file, 'utf8');
  writeFileSync(file, good + '\nConfig.jobs.police.label = nil\n');
  await s.start();
  await s.line(/XEL .* ready/);
  ann = await back(s, 'ann');
  same(ann.data.job.name, 'unemployed', 'meanwhile');
  await sleep(300);
  await s.stop();
  writeFileSync(file, good);
  await s.start();
  await s.line(/XEL .* ready/);
  ann = await back(s, 'ann');
  same([ann.data.job.name, ann.data.job.grade.level], ['police', 3], 'afterwards');
}));

await test('very long text stalls nobody', on({ ours: ['xel_core', 'xel_jobs'] }, async s => {
  const bob = await play(s, 'bob');
  const eve = await play(s, 'eve');
  const answer = async () => { const t = Date.now(); bob.inventory = null; bob.emit('xel:inv:open'); await until('an answer', () => bob.inventory); return Date.now() - t; };
  for (let i = 0; i < 40; i++) eve.say('/call911 a' + '\u0001'.repeat(30000) + 'b');
  for (let i = 0; i < 10; i++) eve.say('/givecash ' + 'a'.repeat(300000) + ' 1');
  for (let i = 0; i < 5; i++) eve.emit('xel:char:create', { firstname: ' '.repeat(30000) + 'a' });
  const ms = await answer();
  if (ms > 1000) throw new Error(`the others waited ${ms} ms`);
  if (s.lines.some(l => /took longer/.test(l))) throw new Error('a script ran out of time');
}));

await test('killed at any instant: a payment is whole on the disk, among many other changes', on({
  probe: `
XEL.registerCommand("busy", { args = { { name = "a", type = "player" }, { name = "b", type = "player" } } }, function(ctx, a)
	local none = function() end
	a.b:addMoney("bank", 1, "first", none) -- the same account, earlier in the queue
	for i = 1, 70 do XEL.society.add("s" .. i, 1, "other people's business", none) end
	a.a:transferMoney(a.b, "bank", 1000, "payment", none)
	for i = 1, 70 do XEL.society.add("s" .. i, 1, "other people's business", none) end
end)`,
}, async s => {
  const ann = await play(s, 'ann'), bob = await play(s, 'bob');
  await sleep(600);
  const db = await s.disk();
  const total = { get: () => db.get("SELECT sum(balance) AS n FROM xel_accounts WHERE account = 'bank'") };
  const seen = new Set();
  for (let i = 0; i < 6; i++) {
    s.process.stdin.write(`busy ${ann.id} ${bob.id}\n`);
    const end = Date.now() + 350;
    while (Date.now() < end) { seen.add(total.get().n); await new Promise(r => setImmediate(r)); }
  }
  db.close();
  // Only whole payments: the sum moves by the 1 that was added, never by 1000.
  for (const n of seen) if (n < 5000 || n > 5006) throw new Error('the disk once held ' + n);
  if (seen.size < 3) throw new Error('saw too little to say: ' + [...seen]);
}));

await test('what can\'t be saved is refused, and takes nothing else with it', on({
  probe: `
XEL.registerCommand("deep", { args = { { name = "a", type = "player" } } }, function(ctx, a)
	local v = {}
	for _ = 1, 31 do v = { v } end
	print("deep", a.a:addItem("phone", 1, v))
	print("meta", a.a:setMeta("deep", v))
	print("paid", a.a:addMoney("bank", 1111, "salary"))
end)`,
}, async s => {
  const bob = await play(s, 'bob');
  await s.run(`deep ${bob.id}`, /paid true/);
  if (s.lines.some(l => /deep true|GAVE UP/.test(l))) throw new Error('taken');
  await until('it to be saved', async () => { const db = await s.disk(); try { return db.get("SELECT balance AS n FROM xel_accounts WHERE account = 'bank'").n === 3611; } finally { db.close(); } });
}));

await test('two scripts on one parked vehicle: the papers stay true', on({
  probe: `
XEL.registerCommand("both", { args = { { name = "seller", type = "player" }, { name = "buyer", type = "player" } } }, function(ctx, a)
	local v = a.seller:giveVehicle("3d45e1e69ec09232", { label = "Sold" })
	local left = 2
	local function done(...) print("answer", ...) left -= 1 if left == 0 then local now = XEL.vehicles.get(v.id) print("owner", now.citizenid, now.state) end end
	XEL.vehicles.transfer(v.id, a.buyer, function(r) done("sold", r ~= nil) end)
	XEL.vehicles.takeOut(a.seller, v.id, nil, function(r) done("out", r ~= nil) end)
end)`,
}, async s => {
  const ann = await play(s, 'ann'), bob = await play(s, 'bob');
  const told = await s.run(`both ${ann.id} ${bob.id}`, /owner (\w+) (\w+)/);
  same([told[1], told[2]], [bob.data.citizenid, 'out'], 'papers');
}));

await test('getting up without help isn\'t free', on({}, async s => {
  const bob = await play(s, 'bob');
  bob.order({ do: 'died', weapon: '0' });
  await until('down', () => bob.data.metadata.isDead);
  await sleep(2500); // their game says they stand again: not our word
  if (!bob.data.metadata.isDead || bob.data.money.bank !== 2500) throw new Error('up for free');
  bob.emit('xel:respawn'); await sleep(400);
  bob.move([900, 900, 10]); await sleep(2000); // nor does walking away do it
  if (!bob.data.metadata.isDead || bob.data.money.bank !== 2500) throw new Error('up by walking away');
  bob.order({ do: 'respawned' }); await sleep(2000);
  if (!bob.data.metadata.isDead || bob.data.money.bank !== 2500) throw new Error('up while kept down');
  bob.order({ do: 'down', on: false }); bob.order({ do: 'respawned' }); // a game that no longer keeps them down, far from there
  await until('the bill', () => bob.data.money.bank === 2000, 6000);
}));

await test('killed while a character is made: all of them or nothing', on({}, async s => {
  for (let i = 0; i < 4; i++) {
    const p = await s.join('p' + i);
    await p.hello();
    p.emit('xel:char:create', { firstname: 'Ann', lastname: 'Dale', dob: '1990-05-17', sex: 'm', nationality: 'American', model: 'casual' });
    await sleep(25 + i * 15);
    await s.crash();
    const db = await s.disk();
    const made = db.all('SELECT citizenid FROM xel_characters');
    for (const { citizenid } of made) {
      const money = db.get(`SELECT count(*) AS n FROM xel_accounts WHERE citizenid = '${citizenid}'`).n;
      const things = db.get(`SELECT count(*) AS n FROM xel_inventories WHERE id = 'player:${citizenid}'`).n;
      if (money !== 2 || things !== 1) throw new Error(`half a character: ${money} accounts, ${things} inventories`);
    }
    db.close();
    await s.start();
    await s.line(/XEL .* ready/);
  }
}));

await test('the job and actions menus: a game names neither the line nor who it is done to', on({ probe: `
XEL.registerJobAction("t_tip", { label = "Tip", jobs = { "police" }, target = true, reach = 3 }, function(_, t) t:addMoney("cash", 100, "tip") end)
register_command("t_duty", function(_, w) XEL.thread(function() print("t_duty", XEL.getPlayer(tonumber(w[1])):setDuty(true)) end) end)
` }, async s => {
  const ann = await play(s, 'ann', [0, 0, 10]), bob = await play(s, 'bob', [1, 0, 10]), eve = await play(s, 'eve', [50, 0, 10]);
  const cash = () => [ann, bob, eve].map(p => p.data.money.cash);
  const before = cash();
  // No job: the key with words of its own, and the event between resources sent from a game.
  eve.emit('xel:jobmenu', eve.id, 'zz_probe', 't_tip');
  eve.emit('xel:actions', eve.id, 'zz_probe', 't_tip');
  eve.emit('xel:jobAction', eve.id, 'zz_probe', 't_tip', eve.id);
  await s.run(`setjob ${ann.id} police 0`, /police/i);
  await s.run(`t_duty ${ann.id}`, /t_duty/);
  ann.emit('xel:jobAction', ann.id, 'zz_probe', 't_tip', eve.id);
  await sleep(800);
  if (eve.ui.def?.items?.some(i => i.label !== 'Give money')) throw new Error('more than what anyone may do, for eve');
  same(cash(), before, 'cash after the lies');
  // The officer's key, with eve's number beside it: the nearest gets it all the same.
  ann.emit('xel:jobmenu', eve.id);
  await ann.choose('Tip');
  await until('bob tipped', () => bob.data.money.cash === before[1] + 100);
  await sleep(300);
  same(cash(), [before[0], before[1] + 100, before[2]], 'cash');
}));

await test('/zone: nothing for who may not use it, and a game can\'t say where its player is', on({ stocks: ['weapons'], probe: `
XEL.zones.box({ name = "vault", from = { x = 100, y = 0, z = 10 }, to = { x = 110, y = 10, z = 10 }, onEnter = function(p) print("IN " .. p.firstname) end })
register_command("t_x", function(_, w) print("t_x", math.round(XEL.getPlayer(tonumber(w[1])):position().x)) end)
` }, async s => {
  const ann = await play(s, 'ann'), eve = await play(s, 'eve');
  const shown = p => p.events.filter(e => e.name === 'xel:client:zone').at(-1)?.args[0];
  let from = eve.events.length;
  eve.say('/zone'); await eve.told(/not allowed to use \/zone/, from);
  for (const line of ['/zone list', '/zone show yard', '/zone remove yard']) {
    from = eve.events.length; eve.say(line); await eve.told(/not allowed/, from);
  }
  if (eve.ui.def?.items?.some(i => i.label !== 'Give money')) throw new Error('more than what anyone may do, for eve');
  // Whoever may use /place may use it, until they no longer may: with the menu open, nothing is drawn or kept.
  await s.run(`setgroup ${ann.id} admin`, /group admin/);
  ann.say('/zone'); await ann.choose('^Draw a new zone'); await ann.choose('^Rectangle');
  await ann.choose('^Put a corner here');
  // The server reads where they stand: the first corner is in before they walk, and they are there before the second.
  await until('the first corner', () => ann.ui.kind === 'menu' && ann.ui.def.items.some(i => i.label === 'Put a corner here' && i.right === '1'));
  ann.move([10, 10, 10]);
  await until('ann at the second', async () => { await s.run(`t_x ${ann.id}`, /t_x/); return /t_x\s+10$/.test(s.lines.findLast(l => /t_x/.test(l)).trim()); });
  await ann.choose('^Put a corner here');
  await until('the shape', () => shown(ann)?.points?.length === 4);
  if (eve.events.some(e => e.name === 'xel:client:zone')) throw new Error('eve sees it');
  const ui = await until('the menu', () => ann.ui.kind === 'menu' && ann.ui.def.items.some(i => i.label === 'Save it' && !i.disabled) && ann.ui);
  await ann.choose('^Save it'); await until('the form', () => ann.ui.kind === 'dialog');
  await s.run(`setgroup ${ann.id} user`, /group user/);
  await until('the marks gone', () => shown(ann) === false);
  await ann.fill({ name: 'yard' }); await sleep(500);
  await s.run('zone list', /0 zones/);
  if (shown(ann) !== false) throw new Error('drawn again');
  // The events between resources and those to a game, sent by a game; an answer to a menu that is gone.
  for (const name of ['xel:zoneChanged', 'xel:client:zone', 'xel:rpc']) eve.emit(name, 'vault', { kind: 'sphere', x: 0, y: 0, z: 10, radius: 50 });
  eve.emit('xel:ui:result', ui.id, 1);
  await sleep(1200);
  same(s.lines.filter(l => /IN /.test(l)).length, 0, 'people in the vault');
  eve.move([105, 5, 10]);
  await s.line(/IN Eve/);
  same(s.errors(), [], 'errors');
}));

await test('a game that says its player aims at a clerk: nobody there, from afar, bare hands, cuffed', on({ probe: `
XEL.registerPlaceType("counter", { label = "Counter", prompt = "x", ped = "random" }, function() end)
XEL.registerPlaceType("bare", { label = "Bare", prompt = "x" }, function() end)
XEL.on("placeAimed", function(player, place) print("AIMED " .. place.type) end)
XEL.registerCommand("tie", {}, function(ctx) for _, p in XEL.getPlayers() do p:setMeta("cuffed", true) end end)
register_command("seen", function() for _, p in XEL.getPlayers() do local w = player(p.source) print("SEEN " .. tostring(w.weapon) .. " " .. math.floor(w.pos.x + 0.5)) end end)
` }, async s => {
  const ann = await play(s, 'ann');
  await s.run(`setgroup ${ann.id} admin`, /group admin/);
  const put = async line => { const from = ann.events.length; ann.say('/place add ' + line); return Number((await ann.told(/^place \d+:/, from)).match(/^place (\d+):/)[1]); };
  const counter = await put('counter one'), bare = await put('bare one');
  const aimed = () => s.lines.filter(l => /AIMED/.test(l)).length;
  // Until the server knows what she holds and where she is.
  const seen = (weapon, x) => until(`${weapon} seen at ${x}`, async () => {
    const [, w, at] = await s.run('seen', /SEEN (\S+) (-?\d+)/);
    return parseInt(w, 16) === parseInt(weapon, 16) && Number(at) === x;
  });
  const hold = async w => { ann.order({ do: 'hold', weapon: w }); await seen(w, 0); };
  // Bare hands, then nobody standing there, then from across the street: nothing.
  await hold('5595784f');
  ann.emit('xel:place:aimed', counter);
  await sleep(600); // the gun she takes next can overtake it on the way
  await hold('362c337e');
  await sleep(600);
  ann.emit('xel:place:aimed', bare);
  await sleep(600);
  ann.move([40, 0, 10]);
  await seen('362c337e', 40);
  ann.emit('xel:place:aimed', counter);
  await sleep(600);
  ann.emit('xel:place:aimed', 99999);
  await sleep(600);
  same(aimed(), 0, 'aims believed');
  // Near, armed and free: heard. Cuffed: no more.
  ann.move([0, 0, 10]);
  await seen('362c337e', 0);
  ann.emit('xel:place:aimed', counter);
  await until('the aim heard', () => aimed() === 1);
  ann.say('/tie');
  await sleep(700);
  ann.emit('xel:place:aimed', counter);
  await sleep(600);
  same(aimed(), 1, 'aims believed while cuffed');
}));

finish();
