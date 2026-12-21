// Every way in that was once found open, kept shut. `node tests/attacks.test.mjs [part of a name]`
// Each of these worked against an earlier version.
import { mkdirSync, writeFileSync, copyFileSync, readFileSync } from 'node:fs';
import { Server, test, finish, until, sleep, root } from './harness.mjs';

// A server, with a resource of the test's own beside the framework's if `probe` is given.
async function boot({ config = '', ours = ['xel_core'], probe } = {}) {
  const s = new Server({ ours, config: 'Config.debug = true\n' + config });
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
  if (s.base) return; // it writes in the file itself
  let ann = await play(s, 'ann');
  await s.run(`giveitem ${ann.id} pistol 1`, /\+1 pistol/);
  const id = ann.data.citizenid;
  await until('it is saved', async () => { const d = await s.disk(); try { return d.get(`SELECT items FROM xel_inventories WHERE id = 'player:${id}'`)?.items.includes('pistol'); } finally { d.close(); } });
  await s.stop();
  const { DatabaseSync } = await import('node:sqlite');
  const db = new DatabaseSync(s.dir + '/data/db/xel_core.db');
  const gun = JSON.parse(db.prepare('SELECT items FROM xel_inventories WHERE id = ?').get('player:' + id).items).find(i => i.name === 'pistol');
  if (!gun.uid) {
    db.close();
    throw new Error('it has no number');
  }
  db.prepare('INSERT INTO xel_inventories(id, items, updated_at) VALUES(?, ?, 1)').run('locker', JSON.stringify([{ ...gun, slot: 1 }, { name: 'rope', count: 2, slot: 2 }]));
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
  bob.order({ do: 'died', weapon: '0' }); await sleep(120);
  bob.move([900, 900, 10]); // the game was faster, and took them to its own hospital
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

await test('the job menu: a game names neither the line nor who it is done to', on({ probe: `
XEL.registerJobAction("t_tip", { label = "Tip", jobs = { "police" }, target = true, reach = 3 }, function(_, t) t:addMoney("cash", 100, "tip") end)
register_command("t_duty", function(_, w) XEL.thread(function() print("t_duty", XEL.getPlayer(tonumber(w[1])):setDuty(true)) end) end)
` }, async s => {
  const ann = await play(s, 'ann', [0, 0, 10]), bob = await play(s, 'bob', [1, 0, 10]), eve = await play(s, 'eve', [50, 0, 10]);
  const cash = () => [ann, bob, eve].map(p => p.data.money.cash);
  const before = cash();
  // No job: the key with words of its own, and the event between resources sent from a game.
  eve.emit('xel:jobmenu', eve.id, 'zz_probe', 't_tip');
  eve.emit('xel:jobAction', eve.id, 'zz_probe', 't_tip', eve.id);
  await s.run(`setjob ${ann.id} police 0`, /police/i);
  await s.run(`t_duty ${ann.id}`, /t_duty/);
  ann.emit('xel:jobAction', ann.id, 'zz_probe', 't_tip', eve.id);
  await sleep(800);
  if (eve.ui.kind) throw new Error('a menu for eve');
  same(cash(), before, 'cash after the lies');
  // The officer's key, with eve's number beside it: the nearest gets it all the same.
  ann.emit('xel:jobmenu', eve.id);
  await ann.choose('Tip');
  await until('bob tipped', () => bob.data.money.cash === before[1] + 100);
  await sleep(300);
  same(cash(), [before[0], before[1] + 100, before[2]], 'cash');
}));

await test('a game that says its player aims at a clerk: nobody there, from afar, bare hands, cuffed', on({ probe: `
XEL.registerPlaceType("counter", { label = "Counter", prompt = "x", ped = "random" }, function() end)
XEL.registerPlaceType("bare", { label = "Bare", prompt = "x" }, function() end)
XEL.on("placeAimed", function(player, place) print("AIMED " .. place.type) end)
XEL.registerCommand("tie", {}, function(ctx) for _, p in XEL.getPlayers() do p:setMeta("cuffed", true) end end)
` }, async s => {
  const ann = await play(s, 'ann');
  await s.run(`setgroup ${ann.id} admin`, /group admin/);
  const put = async line => { const from = ann.events.length; ann.say('/place add ' + line); return Number((await ann.told(/^place \d+:/, from)).match(/^place (\d+):/)[1]); };
  const counter = await put('counter one'), bare = await put('bare one');
  const aimed = () => s.lines.filter(l => /AIMED/.test(l)).length;
  const hold = async w => { ann.order({ do: 'hold', weapon: w }); await sleep(200); };
  // Bare hands, then nobody standing there, then from across the street: nothing.
  await hold('5595784f');
  ann.emit('xel:place:aimed', counter);
  await hold('362c337e');
  await sleep(600);
  ann.emit('xel:place:aimed', bare);
  await sleep(600);
  ann.move([40, 0, 10]);
  await sleep(300);
  ann.emit('xel:place:aimed', counter);
  await sleep(600);
  ann.emit('xel:place:aimed', 99999);
  await sleep(600);
  same(aimed(), 0, 'aims believed');
  // Near, armed and free: heard. Cuffed: no more.
  ann.move([0, 0, 10]);
  await sleep(300);
  ann.emit('xel:place:aimed', counter);
  await until('the aim heard', () => aimed() === 1);
  ann.say('/tie');
  await sleep(700);
  ann.emit('xel:place:aimed', counter);
  await sleep(600);
  same(aimed(), 1, 'aims believed while cuffed');
}));

finish();
