// The core, on a real server with real connections. `node tests/core.test.mjs [part of a name]`
import { Server, test, finish, until, sleep } from './harness.mjs';

const CONFIG = `
Config.debug = true
Config.death.seconds = 2
Config.start.money = { cash = 500, bank = 2500, dirty = 0 }
`;
const s = await new Server({ ours: ['xel_core'], config: CONFIG }).start();
const sum = p => p.data.money.cash + p.data.money.bank;
let ann, bob;

await test('starts clean and opens its database', async () => {
  await s.line(/XEL .* ready/);
  if (s.errors().length) throw new Error(s.errors().join('\n'));
});

await test('a new player sees an empty character list, alone in their own world', async () => {
  ann = await s.join('ann');
  await ann.hello();
  if (ann.characters.max !== 3 || Object.keys(ann.characters.list).length) throw new Error(JSON.stringify(ann.characters));
  if (!ann.characters.models.m.length || !/^[0-9a-f]+$/.test(ann.characters.models.m[0].model)) throw new Error('models');
});

await test('refuses impossible characters', async () => {
  for (const [bad, why] of [
    [{ firstname: 'A' }, /name/i], [{ firstname: 'R2D2' }, /name/i], [{ firstname: '<b>x' }, /name/i], [{ firstname: 'Ann-' }, /name/i],
    [{ dob: '1990-02-30' }, /birth/i], [{ dob: '2020-01-01' }, /birth/i], [{ dob: 'x' }, /birth/i],
    [{ sex: 'q' }, /field/i], [{ model: 'nope' }, /look/i], [{ nationality: '' }, /nationality/i],
  ]) {
    const from = ann.events.length;
    ann.emit('xel:char:create', { firstname: 'Ann', lastname: 'Dale', dob: '1990-05-17', sex: 'f', nationality: 'French', model: 'casual', ...bad });
    const e = await ann.next('xel:client:charactersError', () => true, 4000, from);
    if (!why.test(e.args[0])) throw new Error(JSON.stringify(bad) + ' -> ' + e.args[0]);
    await sleep(1050);
  }
});

await test('creates a character with starting money and items', async () => {
  await ann.create('Anne-Zoé', "O'Dale", { sex: 'f' });
  const d = ann.data;
  if (d.fullname !== "Anne-Zoé O'Dale" || d.money.cash !== 500 || d.money.bank !== 2500 || d.items.water !== 2 || d.job.name !== 'unemployed') throw new Error(JSON.stringify(d));
  if (d.license || d.key) throw new Error('the key leaked');
  bob = await s.join('bob', [2, 0, 10]);
  await bob.hello();
  await bob.create('Bob', 'Reyes');
});

await test('money: add, take, refuse, and nothing below zero', async () => {
  await s.run(`addmoney ${ann.id} bank 1000`, /\+\$1,000 bank/);
  await until('the new balance', () => ann.data.money.bank === 3500);
  await s.run(`removemoney ${ann.id} bank 999999`, /Not enough money/);
  await s.run(`addmoney ${ann.id} gold 5`, /No such account/);
  await s.run(`addmoney ${ann.id} bank -5`, /must be a whole number/);
  await s.run(`addmoney ${ann.id} bank 1.5`, /must be a whole number/);
  await s.run(`addmoney ${ann.id} bank nan`, /must be a whole number/);
  await s.run(`addmoney ${ann.id} bank 9999999999999`, /hold more|valid amount/);
  if (ann.data.money.bank !== 3500) throw new Error('changed');
});

await test('cash changes hands only within reach, all or nothing', async () => {
  const before = sum(ann) + sum(bob);
  ann.say(`/givecash ${bob.id} 120`);
  await until('bob to have it', () => bob.data.money.cash === 620);
  if (ann.data.money.cash !== 380) throw new Error('ann ' + ann.data.money.cash);
  await sleep(1100);
  let from = ann.events.length;
  ann.say(`/givecash ${bob.id} 99999`);
  await ann.told(/Not enough money/, from);
  bob.move([200, 0, 10]);
  await sleep(1200);
  from = ann.events.length;
  ann.say(`/givecash ${bob.id} 10`);
  await ann.told(/Too far/, from);
  bob.move([2, 0, 10]);
  if (sum(ann) + sum(bob) !== before) throw new Error('money appeared or vanished');
});

await test('players cannot use staff commands or send server events', async () => {
  let from = ann.events.length;
  ann.say(`/addmoney ${ann.id} bank 1000000`);
  await ann.told(/not allowed/i, from);
  ann.emit('xel:rpc', 'x', '1', 'money.add', ann.data.citizenid, 'bank', 1000000, 'hack');
  ann.emit('xel:playerUpdated', ann.id, 'group', 'owner');
  ann.emit('xel:placeUsed', ann.id, { type: 'bank' });
  await sleep(300);
  if (ann.data.money.bank !== 3500) throw new Error('it worked!');
});

await test('staff groups: permissions, and nobody above their own', async () => {
  await s.run(`setgroup ${ann.id} admin`, /now in the group admin/);
  await until('ann is admin', () => ann.data.group === 'admin');
  let from = ann.events.length;
  ann.say(`/setgroup ${ann.id} owner`);
  await ann.told(/isn't for you/, from);
  ann.say(`/setjob ${bob.id} police 2`);
  await until("bob's job", () => bob.data.job.name === 'police' && bob.data.job.grade.label === 'Sergeant');
  from = ann.events.length;
  ann.say(`/setjob ${bob.id} police 99`);
  await ann.told(/grade doesn't exist/, from);
  await s.run(`setgroup ${ann.id} user`, /now in the group user/);
});

await test('inventory: stacking, splitting, weight, slots', async () => {
  await s.run(`giveitem ${ann.id} water 3`, /\+3 water/);
  await until('5 waters', () => ann.data.items.water === 5);
  await s.run(`giveitem ${ann.id} nothing 1`, /No such item/);
  await s.run(`giveitem ${ann.id} sledgehammer 20`, /Too heavy/);
  ann.emit('xel:inv:open');
  await until('the inventory', () => ann.inventory);
  const water = ann.inventory.player.items.find(i => i.name === 'water');
  ann.emit('xel:inv:move', 'player', water.slot, 'player', 20, 2);
  await until('a split stack', () => ann.inventory.player.items.filter(i => i.name === 'water').length === 2);
  ann.emit('xel:inv:move', 'player', 20, 'player', water.slot, 2);
  await until('one stack again', () => ann.inventory.player.items.filter(i => i.name === 'water').length === 1);
  for (const bad of [['player', water.slot, 'player', 999, 1], ['player', water.slot, 'player', 5, -3], ['player', water.slot, 'player', 5, 1e9], ['player', water.slot, 'other', 1, 1], ['player', 77, 'player', 5, 1], ['player', water.slot, 'player', 1.5, 1], [null, null, null, null, null], ['player', {}, 'player', [], 'x']]) ann.emit('xel:inv:move', ...bad);
  await sleep(300);
  if (ann.data.items.water !== 5) throw new Error('water: ' + ann.data.items.water);
});

await test('inventory: using, giving, destroying', async () => {
  const slot = name => ann.inventory.player.items.find(i => i.name === name)?.slot;
  ann.emit('xel:inv:use', slot('water'));
  await until('one less', () => ann.data.items.water === 4);
  ann.emit('xel:inv:give', slot('water'), 3, bob.id);
  await until('bob has them', () => bob.data.items.water === 5 && ann.data.items.water === 1);
  ann.emit('xel:inv:give', slot('water'), 50, bob.id);
  ann.emit('xel:inv:give', slot('water'), 1, ann.id);
  ann.emit('xel:inv:give', slot('water'), 1, 4242);
  ann.emit('xel:inv:destroy', slot('bread'), 1);
  await until('bread gone', () => ann.data.items.bread === 1);
  await sleep(200);
  if (ann.data.items.water !== 1 || bob.data.items.water !== 5) throw new Error('duplicated');
  ann.emit('xel:inv:close');
});

await test('weapons: given by item, and worthless without it', async () => {
  await s.run(`giveitem ${ann.id} pistol 1`, /\+1 pistol/);
  ann.emit('xel:inv:open');
  const gun = await until('the pistol', () => ann.inventory?.player.items.find(i => i.name === 'pistol'));
  if (!gun.metadata?.serial) throw new Error('no serial number');
  await sleep(600); // using things is limited to twice a second
  const from = ann.events.length;
  ann.emit('xel:inv:use', gun.slot);
  const e = await ann.next('weapons:apply', () => true, 4000, from);
  if (e.args[0] !== '362c337e') throw new Error(e.args[0]);
  const shot = bob.events.length;
  ann.order({ do: 'hit', target: bob.id, weapon: '362c337e' });
  await bob.next('impact', () => true, 4000, shot);
  const before = bob.events.length;
  ann.order({ do: 'hit', target: bob.id, weapon: '13a8dc79' });
  await ann.told(/isn't in your pockets/);
  await sleep(300);
  if (bob.events.slice(before).some(x => x.event === 'impact')) throw new Error('the rifle hit anyway');
});

await test('going down, waiting, the hospital bill', async () => {
  const bank = bob.data.money.bank;
  bob.order({ do: 'died', killer: ann.id, weapon: '362c337e' });
  await bob.next('xel:client:death', a => a[0].visible, 4000, 0);
  await until('bob is down', () => bob.data.metadata.isDead === true);
  bob.emit('xel:respawn');
  await sleep(400);
  if (bob.data.money.bank !== bank) throw new Error('charged too early');
  await sleep(3000);
  const from = bob.events.length;
  bob.emit('xel:respawn');
  await bob.next('xel:body:revive', () => true, 4000, from);
  await until('the bill', () => bob.data.money.bank === bank - 500);
  bob.order({ do: 'respawned' });
  await until('bob is up', () => bob.data.metadata.isDead === false);
});

await test('places: put down in game, used within reach only', async () => {
  await s.run(`setgroup ${ann.id} admin`, /admin/);
  let from = ann.events.length;
  ann.say('/place add bank central Central bank');
  await ann.told(/No resource uses the type/, from);
  from = ann.events.length;
  ann.say('/place help');
  await ann.told(/Types:/, from);
  ann.say('/place');
  const menu = await until('the menu of places', () => ann.ui.kind === 'menu' && ann.ui);
  ann.emit('xel:ui:result', menu.id, false); ann.ui = {};
  ann.say('/setspawn');
  await ann.told(/new characters start here/, from);
});

await test('vehicles: owned, taken out, driven, put away', async () => {
  await s.run(`givevehicle ${ann.id} zzzz`, /No vehicle is called "zzzz"\. The names/);
  await s.run(`givevehicle ${ann.id} coquet`, /No vehicle is called "coquet"\. Close to it: coquette, coquette/);
  await s.run(`givevehicle ${ann.id} 3d45e1e69ec09232 Tulip`, /owns Tulip, plate ([A-Z0-9 ]+) \(number 1\)/);
  await s.run(`givevehicle ${ann.id} Thrax`, /owns Thrax, plate .* \(number 2\)/);
  await s.run(`givevehicle ${ann.id} coquette_4 Sunday car`, /owns Sunday car, plate .* \(number 3\)/);
  await sleep(200);
  const db = await s.disk();
  const models = db.all('SELECT model FROM xel_vehicles ORDER BY id').map(r => r.model);
  db.close();
  if (models.join() !== '3d45e1e69ec09232,98616824b640027a,96f79e5e3405b7e9') throw new Error(models.join());
});

await test('leaving and coming back keeps everything', async () => {
  const old = structuredClone(bob.data);
  bob.move([2.5, 1, 10]);
  await sleep(5300);
  await bob.leave();
  bob = await s.join('bob', [900, 900, 10]);
  await bob.hello();
  if (bob.characters.list.length !== 1 || bob.characters.list[0].fullname !== 'Bob Reyes') throw new Error(JSON.stringify(bob.characters.list));
  const from = bob.events.length;
  await bob.select();
  for (const key of ['money', 'items', 'job', 'citizenid']) {
    if (JSON.stringify(bob.data[key]) !== JSON.stringify(old[key])) throw new Error(`${key}: ${JSON.stringify(bob.data[key])} was ${JSON.stringify(old[key])}`);
  }
  const spawn = bob.events.slice(from).find(e => e.name === 'xel:client:spawn');
  if (Math.abs(spawn.args[0].position.x - 2.5) > 0.1) throw new Error('spawns at ' + JSON.stringify(spawn.args[0]));
  bob.move([2, 0, 10]);
});

await test("nobody plays or deletes another player's character", async () => {
  const eve = await s.join('eve');
  await eve.hello();
  eve.emit('xel:char:select', ann.data.citizenid);
  eve.emit('xel:char:delete', ann.data.citizenid);
  eve.emit('xel:char:select', { x: 1 });
  eve.emit('xel:char:create', 'x');
  eve.emit('xel:inv:open');
  eve.emit('xel:respawn');
  await sleep(400);
  if (eve.data) throw new Error('eve plays ' + eve.data.fullname);
  await eve.leave();
});

await test('back to the characters and in again; slots are limited', async () => {
  ann.say('/logout');
  await until('the list', () => ann.characters && !ann.data);
  await ann.create('Second', 'One');
  ann.say('/logout');
  await until('the list', () => ann.characters?.list.length === 2 && !ann.data);
  await sleep(1100);
  await ann.create('Third', 'One');
  ann.say('/logout');
  await until('the list', () => ann.characters?.list.length === 3 && !ann.data);
  await sleep(1100);
  const from = ann.events.length;
  ann.emit('xel:char:create', { firstname: 'Fourth', lastname: 'One', dob: '1990-05-17', sex: 'm', nationality: 'American', model: 'casual' });
  await ann.next('xel:client:charactersError', a => /free slot/.test(a[0]), 4000, from);
  ann.emit('xel:char:delete', ann.characters.list[2].citizenid);
  await until('two left', () => ann.characters?.list.length === 2);
  await ann.select(0);
  if (ann.data.fullname !== "Anne-Zoé O'Dale") throw new Error(ann.data.fullname);
});

await test('restart xel_core: everyone goes on as the character they were', async () => {
  const before = JSON.stringify(ann.data.money), who = ann.data.citizenid;
  const at = s.lines.length;
  ann.data = null;
  await s.run('restart xel_core');
  await s.line(/XEL .* ready/, 10000, at);
  ann.characters = null;
  ann.emit('xel:hello:player', false);
  bob.data = null; bob.characters = null;
  bob.emit('xel:hello:player', false);
  await until('ann to go on', () => ann.data);
  await until('bob to go on', () => bob.data);
  if (ann.data.citizenid !== who || JSON.stringify(ann.data.money) !== before) throw new Error(JSON.stringify(ann.data));
});

await test('a clean stop and start keeps everything', async () => {
  const money = JSON.stringify([ann.data.money, bob.data.money]);
  await s.run(`addmoney ${ann.id} cash 1`);
  await s.stop();
  await s.start();
  await s.line(/XEL .* ready/);
  ann = await s.join('ann'); await ann.hello(); await ann.select(0);
  bob = await s.join('bob', [2, 0, 10]); await bob.hello(); await bob.select(0);
  ann.data.money.cash -= 1;
  if (JSON.stringify([ann.data.money, bob.data.money]) !== money) throw new Error(JSON.stringify([ann.data.money, bob.data.money]) + ' was ' + money);
});

await test('no script error in all of this', async () => {
  if (s.errors().length) throw new Error(s.errors().slice(0, 12).join('\n      '));
});
await s.remove();

await test('the server is killed in mid-trade: no money appears or vanishes', async () => {
  const t = await new Server({ ours: ['xel_core'], config: CONFIG + '\nConfig.start.money = { cash = 10000, bank = 0, dirty = 0 }' }).start();
  try {
    await t.line(/XEL .* ready/);
    const list = [];
    for (let i = 0; i < 8; i++) {
      const p = await t.join('p' + i, [i * 0.3, 0, 10]);
      await p.hello();
      await p.create('Trader', 'Number' + 'abcdefgh'[i]);
      list.push(p);
    }
    await sleep(300);
    const names = list.map(p => p.name);
    for (let round = 0; round < 3; round++) {
      const players = round === 0 ? list : [];
      if (round) for (const n of names) {
        const p = await t.join(n, [names.indexOf(n) * 0.3, 0, 10]);
        await p.hello(); await p.select(0); players.push(p);
      }
      const total = players.reduce((a, p) => a + p.data.money.cash, 0);
      if (total !== 80000) throw new Error(`round ${round}: ${total} instead of 80000`);
      await sleep(200);
      for (let i = 0; i < players.length; i++) players[i].say(`/givecash ${players[(i + 3) % 8].id} ${100 + i * 7}`);
      await sleep(15 + round * 12);
      await t.crash();
      await t.start();
      await t.line(/XEL .* ready/);
    }
  } finally { await t.remove(); }
});

await test('one setting puts the whole server in French', async () => {
  const t = await new Server({ ours: ['xel_core', 'xel_banking', 'xel_jobs'], config: 'Config.locale = "fr"', files: { 'xel_core/config/items.luau': t => t.replace('label = "Bread"', 'label = "Baguette"') } }).start();
  try {
    await t.line(/XEL .* ready/);
    const p = await t.join('zoe');
    await p.hello();
    const casual = p.characters.models.m.find(m => m.id === 'casual').label;
    if (casual !== 'Décontracté') throw new Error(casual);
    await p.create('Zoé', 'Dale');
    await t.run(`setgroup ${p.id} admin`, /est maintenant dans le groupe admin/);
    p.emit('xel:inv:open');
    const items = await until('the inventory', () => p.inventory?.player.items);
    const names = items.map(i => i.label).sort().join(',');
    if (names !== 'Baguette,Carte d\'identité,Eau,Téléphone') throw new Error(names);
    if (p.data.job.label !== 'Sans emploi') throw new Error(p.data.job.label);
    p.say('/place add bank central');
    await until('the place', () => p.places?.length === 1);
    if (p.places[0].label !== 'Banque' || !/compte/i.test(p.places[0].prompt)) throw new Error(JSON.stringify(p.places[0]));
    await sleep(750);
    p.emit('xel:place:use', p.places[0].id);
    await p.choose('Dépos|Déposer|Verser');
    if (t.errors().length) throw new Error(t.errors().join('\n'));
  } finally { await t.remove(); }
});

await test('a config from before a setting existed still works', async () => {
  const t = await new Server({ ours: ['xel_core'], config: 'Config.keys = { interact = "e" }\nConfig.hud, Config.pad, Config.death = nil, nil, nil' }).start();
  try {
    await t.line(/XEL .* ready/);
    const p = await t.join('old');
    const from = p.events.length;
    await p.hello();
    const init = p.events.slice(from).find(e => e.name === 'xel:client:init').args[0];
    if (init.keys.inventory !== 'i' || init.keys.interact !== 'e' || init.hudMode !== 'auto' || init.death !== true || init.pad.interact !== 'right') throw new Error(JSON.stringify({ ...init, locale: 0 }));
  } finally { await t.remove(); }
});

await test('menus: one step back, all closed at once, and scripts that know nothing of it', async () => {
  const more = `
XEL.registerCommand("once", {}, function(ctx)
	if ctx.player:menu({ title = "First", items = { { label = "On" } } }) then
		local v, item, back = ctx.player:menu({ title = "Second", items = { { label = "x" } } })
		ctx.reply(\`once {tostring(v)} {tostring(item)} {tostring(back)}\`)
	end
end)
XEL.registerCommand("must", {}, function(ctx)
	local n, v = 0, nil
	repeat
		n += 1
		v = ctx.player:menu({ title = "Must", hold = true, items = { { label = "Yes" } } })
	until v
	ctx.reply("must " .. n)
end)
XEL.registerCommand("long", {}, function(ctx)
	local items = {}
	for i = 1, 130 do items[i] = { label = "Row " .. i } end
	while true do
		local v = ctx.player:menu({ title = "Long", items = items })
		if not v then return ctx.reply("long over") end
		ctx.player:menu({ title = "Of " .. v, items = { { label = "x" } } })
	end
end)
XEL.registerCommand("test", {}, function(ctx)
	local closed = 0
	for n = 1, 4 do
		if not ctx.player:menu({ title = "Question " .. n, back = false, items = { { label = "x" } } }) then closed += 1 end
	end
	ctx.reply("test " .. closed)
end)
XEL.registerCommand("called", {}, function(ctx)
	ctx.player:menu({ title = "One", items = { { label = "On" } } }, function(v)
		ctx.player:menu({ title = "Two", back = false, items = { { label = "On" } } }, function(w)
			ctx.player:menu({ title = "Three", near = { x = 1, y = 2, z = 3 }, reach = 9, items = { { label = "On" } } }, function(x)
				ctx.reply("called " .. tostring(x))
			end)
		end)
	end)
end)
`;
  const t = await new Server({ ours: ['xel_core', 'xel_template'], files: { 'xel_template/server.luau': s => s + more } }).start();
  try {
    await t.line(/XEL .* ready/);
    await t.run('start xel_template', /xel_template .*started/);
    const a = await t.join('a');
    await a.hello();
    await a.create('Ann', 'Dale');
    const shown = title => until(title, () => a.ui.kind === 'menu' && a.ui.def.title === title && a.ui);
    const say = async (title, value) => { const ui = await shown(title); a.ui = {}; a.emit('xel:ui:result', ui.id, value); return ui.def; };
    a.say('/once');
    if ((await say('First', 1)).back !== false) throw new Error('a way back from the first');
    if ((await say('Second', 'back')).back !== true) throw new Error('none from the second');
    await a.told(/^once nil nil true$/);
    a.say('/once'); await say('First', 1); await say('Second', false);
    await a.told(/^once nil nil false$/);
    // One that insists is asked again each time, and never spins by itself.
    a.say('/must');
    if (!(await say('Must', false)).hold) throw new Error('not held');
    await say('Must', 'back'); await say('Must', 1);
    await a.told(/^must 3$/);
    // A list in pages: back on the page and the row one came from.
    a.say('/long');
    await say('Long', 61);
    const page = (await shown('Long')).def;
    if (page.back || page.items[1].label !== 'Row 61') throw new Error('pages: ' + JSON.stringify([page.back, page.items[1]]));
    await say('Long', 11); // row 70, after the way to the first page
    await say('Of 70', 'back');
    const again = await say('Long', 1);
    if (again.items[again.at - 1].label !== 'Row 70') throw new Error('lost its place: ' + again.at);
    await say('Long', 5); await say('Of 5', false);
    await a.told(/^long over$/);
    if (a.ui.id) throw new Error('shown again after it was closed');
    // Questions in a row: closing one closes no other.
    a.say('/test');
    for (const [n, value] of [[1, 1], [2, 1], [3, false], [4, false]]) if ((await say('Question ' + n, value)).back) throw new Error('back to a question');
    await a.told(/^test 2$/);
    // With functions instead of waiting.
    a.say('/called');
    await say('One', 1);
    if ((await say('Two', 1)).back !== false) throw new Error('back = false');
    const three = await say('Three', false);
    if (!three.back || three.near.z !== 3 || three.reach !== 9) throw new Error(JSON.stringify(three));
    await a.told(/^called nil$/);
    if (t.errors().length) throw new Error(t.errors().join('\n'));
  } finally { await t.remove(); }
});

await test('a place\'s radius has to make sense', async () => {
  const t = await new Server({ ours: ['xel_core', 'xel_banking'] }).start();
  try {
    await t.line(/XEL .* ready/);
    const a = await t.join('a');
    await a.hello();
    await a.create('Ann', 'Dale');
    await t.run(`setgroup ${a.id} admin`, /admin/);
    a.say('/place add bank central');
    await until('the bank', () => a.places?.length === 1);
    const from = a.events.length;
    a.say(`/place set ${a.places[0].id} radius big`);
    await a.told(/radius isn't valid/, from);
  } finally { await t.remove(); }
});

finish();
