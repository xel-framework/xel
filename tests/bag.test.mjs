/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The duffel bag: its own room, on the ground, taken from others; and the weapon wheel that follows the pockets.
// `node tests/bag.test.mjs [part of a name]`. The test player says which way it looks and what it holds
// ({do: 'face'}, {do: 'hold'}).
import { appendFileSync } from 'node:fs';
import { Server, test, finish, until, sleep } from './harness.mjs';

// The platform's props.attach, written down: who has what on them. And its props.carry, once `t_carry` is said: a later platform.
const PROPS = `
local hung, last = {}, 0
props = {
	attach = function(id, model, bone, offset)
		last += 1
		hung[last] = \`{id}:{model}:{bone}:{offset.x},{offset.y},{offset.z}\`
		return last
	end,
	detach = function(prop)
		hung[prop] = nil
	end,
}
-- As the platform does: who leaves has nothing on them any more.
on("player_left", function(p)
	for prop, what in table.clone(hung) do
		if what:match("^(%d+):") == tostring(p.id) then
			hung[prop] = nil
		end
	end
end)
register_command("t_carry", function()
	props.carry = function(id, model)
		last += 1
		hung[last] = \`{id}:{model}:carried\`
		return last
	end
end)
-- Another platform calls it wear; its carry is about something else.
register_command("t_wear", function()
	props.wear = props.carry
	props.carry = function() error("not this one") end
end)
register_command("t_hung", function()
	local all = {}
	for prop, what in hung do
		table.insert(all, \`{prop}={what}\`)
	end
	print("t_hung: " .. #all .. " " .. table.concat(all, " "))
end)
`;

const s = await new Server({
  ours: ['xel_core', 'xel_emotes', 'xel_bag'],
  config: 'Config.debug = true\nConfig.weapons.wheel = true\nConfig.inventory.drop.minutes = 15\nConfig.weapons.thrownMinutes = 0.5',
  files: {
    // A platform build after p11.201: its server has select_weapon. Only a game that says so in its hello is
    // given weapons the new way.
    'xel_core/server/weapons.luau': t => 'select_weapon = function() end\n' + t, 'xel_bag/config.luau': t => PROPS + t.replace('helplessMs = 3000', 'helplessMs = 400').replace('snatchMs = 4000', 'snatchMs = 1200').replace('pause = 15', 'pause = 0.2').replace('spared = 60', 'spared = 1') },
}).start();
await s.line(/XEL .* ready/);
const BARE = '5595784f';
const SMALL = ['362c337e', '6b992eee', 'eba4bbde', '9b1c613c'];
// A player whose game does as it is told: a weapon it is given is in the hand, one taken away leaves it empty.
const wire = (p) => {
  p.holds = BARE; p.given = []; p.over = []; p.wheel = new Set(); p.order({ do: 'hold', weapon: BARE });
  const take = p.take.bind(p);
  p.take = e => {
    take(e);
    // `p.mute`: weapons whose coming to the hand their game doesn't tell the server (slow, or never), as may happen.
    const hold = w => { p.holds = w; if (!p.mute?.has(w)) p.order({ do: 'hold', weapon: w }); };
    // `p.slow`: a game that takes as long to do one thing, and refuses whatever is asked meanwhile, as the real one does.
    if (p.slow && e.name === 'weapons:apply' && e.args[2] !== 'give') {
      if (p.busy) return void (p.refused += 1);
      p.busy = true; p.wheel.add(e.args[0]); setTimeout(() => { p.busy = false; hold(e.args[0]); }, p.slow); return;
    }
    // The platform after p11.201: "give" only fills the wheel, "select" only puts one in the hand (or bare hands).
    if (e.name === 'weapons:apply' && e.args[2] === 'give') { p.given.push('g' + e.args[0]); p.wheel.add(e.args[0]); }
    else if (e.name === 'weapons:apply' && e.args[2] === 'select') { p.given.push('s' + e.args[0]); setTimeout(() => hold(e.args[0]), 60); }
    else if (e.name === 'weapons:apply') { if (e.args[0] === '29e48687' && p.holds !== BARE) p.over.push(p.holds); p.given.push(e.args[0]); p.wheel.add(e.args[0]); setTimeout(() => hold(e.args[0]), 60); }
    // As the platform does: a long one goes, a small one only leaves the hand. `p.lag`: ms their game takes to say a
    // weapon taken away left the hand. `p.deaf`: weapons their game doesn't put away when asked. `p.sticky`: weapons that
    // taking away (`disarm`) takes out of the wheel but not out of the hand: only a put-away does (the spare, build 196).
    const away = w => { if (!SMALL.includes(w)) p.wheel.delete(w); if (p.holds === w) hold(BARE); };
    if (e.name === 'xel:body:disarm') { p.given.push('-' + e.args[0].join('-')); const ws = e.args[0].filter(w => !p.sticky?.has(w) || (p.wheel.delete(w), false)); if (p.lag) setTimeout(() => ws.forEach(away), p.lag); else ws.forEach(away); }
    if (e.name === 'xel:body:putaway' && p.holds === e.args[0] && !p.deaf?.has(e.args[0])) { p.given.push('v' + e.args[0]); away(e.args[0]); }
    if (e.name === 'xel:ui:progress') setTimeout(() => p.emit('xel:ui:result', e.args[0], true), e.args[1].ms + 20);
  };
  return p;
};
const arrive = async (name, first, at) => { const p = wire(await s.join(name, at)); await p.hello(); await p.create(first, 'Moss'); return p; };
const list = (box) => Object.values(box?.items ?? {}); // an empty one comes as {}
const items = (box) => Object.fromEntries(list(box).map(i => [i.name, i.count]));
const slot = (box, name) => list(box).find(i => i.name === name)?.slot;
const open = async (p, label) => { p.emit('xel:inv:close'); p.inventory = null; await sleep(350); p.emit('xel:inv:open'); await until(`${p.name}'s pockets`, () => p.inventory?.player && (!label || p.inventory.other?.label === label)); return p.inventory; };
// Their games ask for their character again, as they do when the core has been started anew.
const restart = async () => {
  const at = s.lines.length; // the line of this start, not of the one before
  await s.run('restart xel_core'); await s.line(/XEL .* ready/, 10000, at);
  for (const p of [ann, bob].filter(Boolean)) { p.data = null; p.characters = null; p.ui = {}; await p.hello(); if (!p.data) await p.select(0); }
  await sleep(300);
};
const stand = (p, x, y, heading) => { p.move([x, y, 10]); p.order({ do: 'face', heading }); };
const shows = (p, text) => until(`${p.name} to be offered "${text}"`, () => p.events.findLast(e => e.name === 'xel_bag:offer')?.args[0] === text);
let ann, bob;

await test('two players; a bag opens beside the pockets, with room of its own', async () => {
  ann = await arrive('ann', 'Ann', [0, 0, 10]); bob = await arrive('bob', 'Bob', [50, 0, 10]);
  await open(ann);
  if (ann.inventory.other) throw new Error('something beside the pockets: ' + ann.inventory.other.label);
  await s.run(`giveitem ${ann.id} duffelbag 1`, /duffelbag|Duffel/i);
  await s.run(`giveitem ${ann.id} orange 6`, /orange/i);
  const inv = await open(ann, 'Duffel bag');
  if (inv.other.slots !== 24 || inv.other.maxWeight !== 30000) throw new Error(JSON.stringify(inv.other));
  ann.emit('xel:inv:move', 'player', slot(inv.player, 'orange'), 'other', 0, 4);
  await until('four in the bag', () => items(ann.inventory.other).orange === 4 && items(ann.inventory.player).orange === 2);
  await until('the hand going in', () => ann.events.some(e => e.name === 'xel:body:anim' && e.args[0] === 'bag_in'));
});

await test('one bag for each, none in another, and not thrown away with things in it', async () => {
  await s.run(`giveitem ${ann.id} duffelbag 1`, /already carry a bag/i);
  const inv = await open(ann, 'Duffel bag'); let from = ann.events.length;
  ann.emit('xel:inv:move', 'player', slot(inv.player, 'duffelbag'), 'other', 5, 1); await ann.told(/fit into a bag/, from);
  from = ann.events.length; ann.emit('xel:inv:move', 'player', slot(inv.player, 'duffelbag'), 'other', slot(inv.other, 'orange'), 1); await ann.told(/fit into a bag/, from);
  from = ann.events.length; ann.emit('xel:inv:destroy', slot(inv.player, 'duffelbag'), 1); await ann.told(/Empty it first/, from);
  if (!slot((await open(ann, 'Duffel bag')).player, 'duffelbag')) throw new Error('gone');
});

await test('what is in the bag is kept: leaving, coming back, a restart of the core', async () => {
  await ann.leave(); ann = wire(await s.join('ann', [0, 0, 10])); await ann.hello(); if (!ann.data) await ann.select(0);
  if (items((await open(ann, 'Duffel bag')).other).orange !== 4) throw new Error('after leaving');
  await restart();
  if (items((await open(ann, 'Duffel bag')).other).orange !== 4) throw new Error('after a restart');
});

await test('on the ground: anyone can look into it or take it, and who has it open sees it go', async () => {
  const inv = await open(ann, 'Duffel bag');
  ann.emit('xel:inv:drop', slot(inv.player, 'duffelbag'), 1);
  await until('the pockets stay open without it', () => ann.inventory.player && !ann.inventory.other && !slot(ann.inventory.player, 'duffelbag'));
  bob.move([1, 0, 10]);
  const pile = await until('the bag at their feet', () => bob.events.findLast(e => e.name === 'xel:client:drops')?.args[0][0]);
  bob.emit('xel:drop:take', pile.id); await bob.choose('Open it');
  await until('what is in it', () => items(bob.inventory?.other).orange === 4);
  bob.emit('xel:inv:move', 'other', slot(bob.inventory.other, 'orange'), 'player', 0, 1);
  await until('one for bob', () => items(bob.inventory.player).orange === 1 && items(bob.inventory.other).orange === 3);
  // Ann takes it up while Bob still looks into it.
  ann.emit('xel:drop:take', pile.id); await ann.choose('Take the bag'); await sleep(300);
  const n = slot(bob.inventory.other, 'orange'); for (let i = 0; i < 5; i++) bob.emit('xel:inv:move', 'other', n, 'player', 0, 1); await sleep(1500);
  const a = await open(ann, 'Duffel bag'), b = await open(bob);
  if (items(a.other).orange !== 3 || items(b.player).orange !== 1 || b.other) throw new Error(JSON.stringify([items(a.other), items(b.player)]));
});

// Whose bags are seen on them: {player: prop}.
const hung = async () => Object.fromEntries([...(await s.run('t_hung', /t_hung: (.*)/))[1].matchAll(/(\d+)=(\d+):cc8b2ec5037e818d:(61625:0,0\.12,0\.1|carried)/g)].map(m => [m[2], +m[1]]));
const lies = (p, from) => p.events.slice(from).findLast(e => e.name === 'xel:client:drops' && e.args[0][0])?.args[0][0];

await test('the bag is seen on who has it, and changes places when the hand of the gesture reaches it', async () => {
  await until('one bag, on ann', async () => { const h = await hung(); return h[ann.id] && Object.keys(h).length === 1; });
  const inv = await open(ann, 'Duffel bag'), from = ann.events.length, at = Date.now();
  ann.emit('xel:inv:drop', slot(inv.player, 'duffelbag'), 1);
  await until('the gesture', () => ann.events.slice(from).some(e => e.name === 'xel:body:anim' && e.args[0] === 'bag_down'));
  if (!(await hung())[ann.id] || lies(ann, from)) throw new Error('before the hand is there');
  const pile = await until('the bag on the ground', () => lies(ann, from));
  if (Date.now() - at < 550) throw new Error(`after ${Date.now() - at} ms`);
  await until('and not on her', async () => !(await hung())[ann.id]);
  // In front of her feet, not under them.
  const far = Math.hypot(pile.x - 0, pile.y - 0); if (far < 0.3 || far > 0.5) throw new Error(JSON.stringify(pile));
  const up = ann.events.length; ann.emit('xel:drop:take', pile.id); await ann.choose('Take the bag');
  await until('the gesture again', () => ann.events.slice(up).some(e => e.name === 'xel:body:anim' && e.args[0] === 'bag_up'));
  if ((await hung())[ann.id]) throw new Error('on her before the hand is there');
  await until('on her again', async () => (await hung())[ann.id]);
});

await test('where the platform has the game carry it, the game does', async () => {
  const has = async () => (await s.run('t_hung', /t_hung: (.*)/))[1];
  if (/carried/.test(await has())) throw new Error('before it can');
  const prop = (await hung())[ann.id]; await s.run('t_carry'); await sleep(300);
  if ((await hung())[ann.id] !== prop) throw new Error('hung again for nothing');
  const inv = await open(ann, 'Duffel bag'), from = ann.events.length; ann.emit('xel:inv:drop', slot(inv.player, 'duffelbag'), 1);
  const pile = await until('on the ground', () => lies(ann, from)); await until('off her', async () => !(await hung())[ann.id]);
  ann.emit('xel:drop:take', pile.id); await ann.choose('Take the bag');
  await until('carried', async () => /:carried/.test(await has()) && (await hung())[ann.id]);
  await s.run('t_wear'); const again = await open(ann, 'Duffel bag'), then = ann.events.length; ann.emit('xel:inv:drop', slot(again.player, 'duffelbag'), 1);
  const other = await until('on the ground again', () => lies(ann, then)); await until('off her again', async () => !(await hung())[ann.id]);
  ann.emit('xel:drop:take', other.id); await ann.choose('Take the bag');
  await until('worn', async () => /:carried/.test(await has()) && (await hung())[ann.id]);
});

await test('put down with the game\'s own wheel: it lies where the game says, without a gesture; not on another\'s word', async () => {
  const prop = (await hung())[ann.id], from = ann.events.length;
  bob.emit('xel_bag:down', prop, 1, 0, 10); ann.emit('xel_bag:down', prop + 50, 0, 0.6, 10); ann.emit('xel_bag:down', 'x', {}, null); await sleep(900);
  if (lies(ann, from) || (await hung())[ann.id] !== prop) throw new Error('put down by a lie');
  // Told of a place far away, it lies at their own feet.
  ann.emit('xel_bag:down', prop, 300, 300, 10);
  let pile = await until('at her feet', () => lies(ann, from)); if (Math.hypot(pile.x, pile.y) > 0.6) throw new Error(JSON.stringify(pile));
  await until('off her', async () => !(await hung())[ann.id]);
  ann.emit('xel_bag:down', prop, 0, 0.6, 10); await sleep(300); // a bag she no longer has
  let up = ann.events.length; ann.emit('xel:drop:take', pile.id); await ann.choose('Take the bag');
  const again = await until('on her again', async () => (await hung())[ann.id]); up = ann.events.length;
  ann.emit('xel_bag:down', again, 0.2, -0.6, 10);
  pile = await until('where the game says', () => lies(ann, up)); if (Math.abs(pile.x - 0.2) > 0.01 || Math.abs(pile.y + 0.6) > 0.01) throw new Error(JSON.stringify(pile));
  if (ann.events.slice(up).some(e => e.name === 'xel:body:anim')) throw new Error('a gesture on top of the game\'s own');
  ann.emit('xel:drop:take', pile.id); await ann.choose('Take the bag'); await sleep(800);
  if (items((await open(ann, 'Duffel bag')).other).orange !== 3) throw new Error('not whole');
});

await test('a bag on the ground is still there after a restart, with what is in it', async () => {
  const inv = await open(ann, 'Duffel bag'); ann.emit('xel:inv:drop', slot(inv.player, 'duffelbag'), 1); await sleep(700);
  const from = bob.events.length; await restart();
  const pile = await until('the bag again', () => bob.events.slice(from).findLast(e => e.name === 'xel:client:drops' && e.args[0][0])?.args[0][0]);
  bob.move([1, 0, 10]); bob.emit('xel:drop:take', pile.id); await bob.choose('Take the bag'); await sleep(400);
  if (items((await open(bob, 'Duffel bag')).other).orange !== 3) throw new Error(JSON.stringify(items(bob.inventory.other)));
});

const key = async (p) => { p.emit('xel_bag:take'); };
await test('from who has their hands up: bob loses the bag with all that is in it', async () => {
  stand(bob, 0, 0, 0); stand(ann, 0, 1, 180); // face to face
  await sleep(900); if (ann.events.findLast(e => e.name === 'xel_bag:offer')?.args[0]) throw new Error('offered though bob looks at her');
  bob.emit('xel_emotes:hands'); // the key, as /e handsup
  await shows(ann, 'Take the bag'); await key(ann);
  await ann.told(/You have the bag/, 0); await bob.told(/Ann Moss took your bag/, 0);
  if (items((await open(ann, 'Duffel bag')).other).orange !== 3 || slot((await open(bob)).player, 'duffelbag')) throw new Error('not whole');
  bob.emit('xel_emotes:ended');
});

await test('from behind: it works while they look away, and not once they turn round or go', async () => {
  await sleep(1200); stand(ann, 0, 0, 0); stand(bob, 0, -1, 0); // bob behind her, both look north
  await shows(bob, 'Pull the bag off'); let from = ann.events.length, mine = bob.events.length;
  await key(bob); await ann.told(/pulling at your bag/, from); await sleep(400); stand(ann, 0, 0, 180);
  await bob.told(/turned round/, mine, 4000);
  await sleep(1300); stand(ann, 0, 0, 0); await shows(bob, 'Pull the bag off'); mine = bob.events.length;
  await key(bob); await sleep(400); stand(ann, 0, 9, 0); await bob.told(/got away/, mine, 4000);
  await sleep(1300); stand(ann, 0, 0, 0); await shows(bob, 'Pull the bag off'); from = ann.events.length;
  await key(bob); await ann.told(/Somebody took your bag/, from, 5000);
  if (items((await open(bob, 'Duffel bag')).other).orange !== 3) throw new Error('not whole');
});

await test('a game that lies: no bag from afar, from the front, or without being offered', async () => {
  stand(ann, 30, 0, 0); stand(bob, 0, 0, 0); await sleep(900); for (let i = 0; i < 5; i++) ann.emit('xel_bag:take'); await sleep(700);
  stand(ann, 0, 1, 180); await sleep(900); for (let i = 0; i < 5; i++) ann.emit('xel_bag:take', bob.id); await sleep(900);
  if (!slot((await open(bob, 'Duffel bag')).player, 'duffelbag')) throw new Error('it is gone');
});

await test('two hands in one bag, hundreds of moves: never one thing more or less', async () => {
  for (const [p, what] of [[ann, 'bread 9'], [bob, 'cola 7'], [bob, 'lockpick 11']]) await s.run(`giveitem ${p.id} ${what}`, /./);
  stand(ann, 0, 0, 0); stand(bob, 1, 0, 0); await sleep(300);
  const inv = await open(bob, 'Duffel bag'); bob.emit('xel:inv:drop', slot(inv.player, 'duffelbag'), 1);
  const pile = await until('the bag on the ground, once the hand is there', () => ann.events.findLast(e => e.name === 'xel:client:drops')?.args[0][0]);
  for (const p of [ann, bob]) { p.emit('xel:drop:take', pile.id); await p.choose('Open it'); await until('open', () => p.inventory?.other); }
  const all = () => { const t = {}; for (const box of [ann.inventory.player, bob.inventory.player, ann.inventory.other]) for (const [k, v] of Object.entries(items(box))) t[k] = (t[k] ?? 0) + v; return t; };
  await sleep(300); const sum = {}; const add = box => { for (const i of list(box)) sum[i.name] = (sum[i.name] ?? 0) + i.count; }; add(ann.inventory.player); add(bob.inventory.player); add(ann.inventory.other);
  for (let r = 0; r < 60; r++) { for (const p of [ann, bob]) { const [f, t] = Math.random() < 0.5 ? ['player', 'other'] : ['other', 'player']; p.emit('xel:inv:move', f, 1 + Math.floor(Math.random() * 6), t, Math.floor(Math.random() * 7), 1 + Math.floor(Math.random() * 4)); } await sleep(60); }
  await sleep(900); const after = {}; for (const box of [ann.inventory.player, bob.inventory.player, ann.inventory.other]) for (const i of list(box)) after[i.name] = (after[i.name] ?? 0) + i.count;
  const same = JSON.stringify(Object.entries(sum).sort()) === JSON.stringify(Object.entries(after).sort()); if (!same) throw new Error(JSON.stringify([sum, after]));
  ann.emit('xel:drop:take', pile.id); bob.emit('xel:drop:take', pile.id); await Promise.all([ann.choose('Take the bag'), bob.choose('Take the bag')]); await sleep(1500);
  const who = [ann, bob].filter(p => p.events && true); let n = 0; for (const p of who) if (slot((await open(p)).player, 'duffelbag')) n++; if (n !== 1) throw new Error(n + ' bags');
});

await test('the weapon wheel: what is in the pockets is in it, what is in the bag is not', async () => {
  const has = [ann, bob].find(p => slot(p.inventory.player, 'duffelbag')); const p = has; 
  p.given.length = 0;
  await s.run(`giveitem ${p.id} pistol 1`, /./); await s.run(`giveitem ${p.id} knife 1`, /./);
  await until('both, then empty hands', () => p.given.includes('362c337e') && p.given.includes('6b992eee') && p.given.at(-1)?.startsWith('v') && p.holds === BARE);
  if (p.wheel.size !== 2) throw new Error('something else is in the wheel: ' + [...p.wheel]);
  const inv = await open(p, 'Duffel bag'); p.given.length = 0;
  p.emit('xel:inv:move', 'player', slot(inv.player, 'pistol'), 'other', 0, 1); await until('out of the wheel', () => p.given.includes('-362c337e'));
  await sleep(600); if (p.given.includes('362c337e')) throw new Error('and back in');
  p.emit('xel:inv:move', 'other', slot(p.inventory.other, 'pistol'), 'player', 0, 1); await until('in it again', () => p.given.includes('362c337e') && p.holds === BARE);
  // Used from the pockets it is in the hand; used again, the hand is empty and it stays in the wheel.
  p.given.length = 0; await sleep(600); p.emit('xel:inv:use', slot(p.inventory.player, 'pistol')); await until('in the hand', () => p.holds === '362c337e');
  await sleep(600); p.emit('xel:inv:use', slot(p.inventory.player, 'pistol')); await until('put away', () => p.holds === BARE); if (p.given.includes('-362c337e')) throw new Error('it left the wheel');
  // Something new while one is in the hand: that one is there again after.
  await sleep(600); p.emit('xel:inv:use', slot(p.inventory.player, 'pistol')); await until('in the hand', () => p.holds === '362c337e'); p.given.length = 0;
  await s.run(`giveitem ${p.id} rifle 1`, /./); await until('the pistol again', () => p.given.includes('13a8dc79') && p.given.at(-1) === '362c337e' && p.holds === '362c337e');
});

let rodder;
await test('a small weapon that left the pockets is of no use in the wheel, and nothing else stays in it', async () => {
  const p = [ann, bob].find(p => p.wheel.has('13a8dc79')), KNIFE = '6b992eee', PISTOL = '362c337e';
  await sleep(1200); let inv = await open(p); p.emit('xel:inv:drop', slot(inv.player, 'knife'), 1); await until('taken back', () => p.given.includes('-' + KNIFE));
  if (!p.wheel.has(KNIFE)) throw new Error('the test before the test'); await sleep(1700);
  // Picked in the wheel, twice; and what is in the pockets stays in the hand.
  for (let i = 0; i < 2; i++) { const from = p.events.length; p.holds = KNIFE; p.order({ do: 'hold', weapon: KNIFE }); await until('out of the hand', () => p.holds === BARE); if (i === 0) await p.told(/isn't in your pockets any more/, from); await sleep(1700); }
  p.holds = PISTOL; p.order({ do: 'hold', weapon: PISTOL }); await sleep(1200); if (p.holds !== PISTOL) throw new Error('the pistol is theirs');
  // No long one left. A fishing rod is held in both hands like a bat (melee): it isn't put in the wheel, so no spare comes
  // over it either. On build 196 it fell at the player's feet that way as they joined, with "That isn't in your pockets".
  for (const name of ['pistol', 'rifle']) { inv = await open(p); const at = slot(inv.player, name); if (at) { p.emit('xel:inv:drop', at, 1); await sleep(700); } }
  await until('the rifle gone', () => !p.wheel.has('13a8dc79')); p.given.length = 0; let from = p.events.length;
  await s.run(`giveitem ${p.id} fishingrod 1`, /./); await sleep(2500);
  if (p.given.length) throw new Error('given for a fishing rod: ' + p.given);
  if (p.events.slice(from).some(e => /isn't in your pockets/.test(JSON.stringify(e.args)))) throw new Error('told a weapon left them');
  const left = [...p.wheel].filter(w => !SMALL.includes(w)); if (left.length) throw new Error('in the wheel: ' + left);
  rodder = p;
  // Picked up again it is theirs again.
  await s.run(`giveitem ${p.id} knife 1`, /./); await until('empty', () => p.given.includes(KNIFE) && p.holds === BARE); await sleep(1700);
  p.holds = KNIFE; p.order({ do: 'hold', weapon: KNIFE }); await sleep(1200); if (p.holds !== KNIFE) throw new Error('it was taken though it is in the pockets');
});

const BAT = '29e48687', RIFLE = '13a8dc79', PISTOL = '362c337e';
await test('a bat never goes over or under another weapon: it would fall to the ground (build 196)', async () => {
  const p = rodder; await sleep(1700); p.given.length = 0; let from = p.events.length;
  // Into the pockets: not into the wheel, and no spare comes for it.
  await s.run(`giveitem ${p.id} bat 1`, /./); await sleep(2500);
  if (p.given.length) throw new Error('given for a bat: ' + p.given);
  if (p.events.slice(from).some(e => /isn't in your pockets/.test(JSON.stringify(e.args)))) throw new Error('told a weapon left them');
  // Used, it is in the hand.
  let inv = await open(p); p.emit('xel:inv:use', slot(inv.player, 'bat')); await until('the bat in the hand', () => p.holds === BAT);
  // Something new comes while it is held: the bat goes back to the pockets first, and is in the hand again after.
  await sleep(600); p.given.length = 0;
  await s.run(`giveitem ${p.id} pistol 1`, /./);
  await until('the pistol, then the bat', () => p.given.includes(PISTOL) && p.given.at(-1) === BAT && p.holds === BAT);
  if (p.given.indexOf('-' + BAT) < 0 || p.given.indexOf('-' + BAT) > p.given.indexOf(PISTOL)) throw new Error('the bat was in the hand as the pistol came: ' + p.given);
  if (p.given.includes(RIFLE)) throw new Error('a spare came: ' + p.given);
  // Used again: out of the hand the way it goes without the wheel, never with a spare over it.
  await sleep(600); p.given.length = 0; from = p.events.length;
  inv = await open(p); p.emit('xel:inv:use', slot(inv.player, 'bat')); await until('bare hands', () => p.holds === BARE && p.given.includes('-' + BAT));
  await sleep(1700); if (p.given.some(w => !w.startsWith('-'))) throw new Error('given meanwhile: ' + p.given);
  if (p.events.slice(from).some(e => /isn't in your pockets/.test(JSON.stringify(e.args)))) throw new Error('told a weapon left them');
  // Another weapon used while the bat is held: the bat back to the pockets first.
  inv = await open(p); p.emit('xel:inv:use', slot(inv.player, 'bat')); await until('the bat again', () => p.holds === BAT); await sleep(600); p.given.length = 0;
  inv = await open(p); p.emit('xel:inv:use', slot(inv.player, 'pistol')); await until('the pistol', () => p.holds === PISTOL);
  if (p.given.join() !== `-${BAT},${PISTOL}`) throw new Error('not the bat away first: ' + p.given);
});

await test("a bat their game doesn't say is in the hand: put away before a pistol comes, and never given twice", async () => {
  const p = rodder; const drawn = (inv, name) => list(inv.player).find(i => i.name === name)?.drawn === true;
  // The pistol from the test before goes away first; the bat comes, but their game doesn't tell the server.
  let inv = await open(p); p.emit('xel:inv:use', slot(inv.player, 'pistol')); await until('bare hands', () => p.holds === BARE); await sleep(1700);
  p.mute = new Set([BAT]); p.given.length = 0;
  inv = await open(p); p.emit('xel:inv:use', slot(inv.player, 'bat')); await until('the bat in the hand', () => p.holds === BAT);
  await sleep(600); inv = await open(p); if (!drawn(inv, 'bat')) throw new Error('the bat is not marked as out');
  // A pistol given: the bat goes back to the pockets first, as XEL knows it is out.
  p.given.length = 0; await s.run(`removeitem ${p.id} pistol 1`, /./); await sleep(1500); p.given.length = 0;
  await s.run(`giveitem ${p.id} pistol 1`, /./);
  await until('the pistol', () => p.given.includes(PISTOL), 15000); await sleep(3000);
  const away = p.given.indexOf('-' + BAT); if (away < 0 || away > p.given.indexOf(PISTOL)) throw new Error('the bat was in the hand as the pistol came: ' + p.given);
  if (p.given.includes(RIFLE)) throw new Error('a spare came: ' + p.given);
  const back = p.given.lastIndexOf(BAT); if (back >= 0 && p.given.slice(0, back).lastIndexOf(PISTOL) > p.given.slice(0, back).lastIndexOf('v' + PISTOL)) throw new Error('the bat came over the pistol: ' + p.given);
  // Another weapon used while the bat is out: the bat away first.
  if (!p.given.includes(BAT)) { inv = await open(p); p.emit('xel:inv:use', slot(inv.player, 'bat')); await until('the bat again', () => p.holds === BAT); }
  await sleep(1700); p.given.length = 0;
  inv = await open(p); p.emit('xel:inv:use', slot(inv.player, 'pistol')); await until('the pistol', () => p.holds === PISTOL);
  if (p.given.join() !== `-${BAT},${PISTOL}`) throw new Error('not the bat away first: ' + p.given);
  inv = await open(p); p.emit('xel:inv:use', slot(inv.player, 'pistol')); await until('bare hands', () => p.holds === BARE); await sleep(1700);
  // The bat falls out of the hand in their game (a pickup took its place, say): XEL still has it out. Used: it is put away,
  // and no second bat is given. Used once more: one bat comes.
  inv = await open(p); p.emit('xel:inv:use', slot(inv.player, 'bat')); await until('the bat in the hand', () => p.holds === BAT); await sleep(1700);
  p.holds = BARE; p.given.length = 0;
  inv = await open(p); p.emit('xel:inv:use', slot(inv.player, 'bat')); await until('put away', () => p.given.includes('-' + BAT));
  await sleep(1700); if (p.given.includes(BAT)) throw new Error('a second bat was given: ' + p.given);
  inv = await open(p); if (drawn(inv, 'bat')) throw new Error('still marked as out');
  inv = await open(p); p.emit('xel:inv:use', slot(inv.player, 'bat')); await until('one bat', () => p.given.filter(w => w === BAT).length === 1 && p.holds === BAT);
  await sleep(600); inv = await open(p); p.emit('xel:inv:use', slot(inv.player, 'bat')); await until('put away again', () => p.holds === BARE);
  p.mute = null;
});

await test("a pistol given over a bat, as in the game: no warning for the spare, and the bat comes back to bare hands (build 196)", async () => {
  // Only a bat and a pistol, as in the game. The pistol doesn't leave the hand when asked, so the spare comes to empty it;
  // taken back, the spare stays in the hand until it is put away (run H: 5 s, until `strays` did it), and their game takes
  // 2 s to say a weapon taken away is gone.
  const p = await arrive('eve', 'Eve', [300, 0, 10]); await sleep(1500);
  await s.run(`giveitem ${p.id} bat 1`, /./); await sleep(1500);
  let inv = await open(p); p.emit('xel:inv:use', slot(inv.player, 'bat')); await until('the bat in the hand', () => p.holds === BAT); await sleep(600);
  p.deaf = new Set([PISTOL]); p.sticky = new Set([RIFLE]); p.lag = 2000; p.given.length = 0; p.over.length = 0; const from = p.events.length;
  try {
    await s.run(`giveitem ${p.id} pistol 1`, /./);
    await until('the pistol', () => p.given.includes(PISTOL), 15000);
    await until('the bat back in the hand', () => p.given.lastIndexOf(BAT) > p.given.indexOf(PISTOL) && p.holds === BAT, 15000);
    await sleep(2500);
  } finally { p.deaf = null; p.sticky = null; p.lag = 0; }
  if (!p.given.includes('v' + RIFLE)) throw new Error('the spare was not put away: ' + p.given);
  if (p.given.indexOf('-' + BAT) < 0 || p.given.indexOf('-' + BAT) > p.given.indexOf(PISTOL)) throw new Error('the bat was in the hand as the pistol came: ' + p.given);
  if (p.over.length) throw new Error('the bat came over ' + p.over + ': ' + p.given);
  if (p.events.slice(from).some(e => /isn't in your pockets/.test(JSON.stringify(e.args)))) throw new Error('told a weapon left them: ' + p.given);
  if (p.given.filter(w => w === BAT).length !== 1 || p.holds !== BAT) throw new Error('not one bat in the hand: ' + p.given);
  inv = await open(p); p.emit('xel:inv:use', slot(inv.player, 'bat')); await until('put away', () => p.holds === BARE);
  // A spare their game doesn't put away either: the bat can't come back over it and stays in the pockets, and the spare,
  // put away again and again, is still no stray.
  await sleep(1700); inv = await open(p); p.emit('xel:inv:use', slot(inv.player, 'bat')); await until('the bat again', () => p.holds === BAT); await sleep(600);
  await s.run(`removeitem ${p.id} pistol 1`, /./); await sleep(1500);
  p.deaf = new Set([PISTOL, RIFLE]); p.sticky = new Set([RIFLE]); p.given.length = 0; p.over.length = 0; const again = p.events.length;
  try {
    await s.run(`giveitem ${p.id} pistol 1`, /./);
    await until('the spare', () => p.given.includes(RIFLE), 15000); await sleep(8000);
  } finally { p.deaf = null; p.sticky = null; }
  await until('the spare put away at last', () => p.holds === BARE);
  inv = await open(p); if (list(inv.player).find(i => i.name === 'bat')?.drawn) throw new Error('the bat is marked as out: ' + p.given);
  if (p.over.length) throw new Error('the bat came over ' + p.over + ': ' + p.given);
  if (p.events.slice(again).some(e => /isn't in your pockets/.test(JSON.stringify(e.args)))) throw new Error('told the spare left them: ' + p.given);
  await p.leave();
});

await test('a bat thrown with the game\'s own throw is never had twice: whoever picks it up has its item, once', async () => {
  // As seen on p11.202: the bat in the hand, the game lets them aim and throw it. It lies on the ground as the game's own
  // pickup, and their game says the hand is bare. Before, the item still said "Out": put away and used again, a second bat.
  const p = await arrive('hal', 'Hal', [500, 0, 10]); const q = await arrive('ivy', 'Ivy', [505, 0, 10]); const came = Date.now();
  await sleep(1500); await s.run(`giveitem ${p.id} bat 1`, /./); await sleep(1500);
  const has = async (who) => list((await open(who)).player).filter(i => i.name === 'bat');
  const pick = (who) => { who.holds = BAT; who.order({ do: 'hold', weapon: BAT }); };
  const toss = (who) => { who.holds = BARE; who.order({ do: 'hold', weapon: BARE }); };
  const piles = (who, from) => who.events.slice(from).filter(e => e.name === 'xel:client:drops' && e.args[0].some(x => /Baseball bat/.test(x.prompt)));
  let inv = await open(p); p.emit('xel:inv:use', slot(inv.player, 'bat')); await until('the bat in the hand', () => p.holds === BAT); await sleep(700);
  let from = p.events.length; p.given.length = 0;
  toss(p);
  await p.told(/left your hands. Pick it up again/, from);
  if ((await has(p)).length) throw new Error('the bat is still in the pockets');
  await sleep(1000); if (piles(p, from).length) throw new Error('an XEL pile came at once');
  // The thrower picks the game's one up: the item is back, out, in the hand; nothing taken off, no second bat.
  await sleep(Math.max(0, came + 16000 - Date.now())); // after the sweeps of a new character, which take anything not in the pockets
  from = p.events.length; pick(p);
  await p.told(/Picked up/, from);
  let bats = await has(p); if (bats.length !== 1 || !bats[0].drawn) throw new Error('not one bat, out: ' + JSON.stringify(bats));
  await sleep(1700);
  if (p.holds !== BAT) throw new Error('taken off the hand');
  if (p.events.slice(from).some(e => /isn't in your pockets/.test(JSON.stringify(e.args)))) throw new Error('told it is not theirs');
  if (p.given.includes(BAT)) throw new Error('a bat was given: ' + p.given);
  inv = await open(p); p.emit('xel:inv:use', slot(inv.player, 'bat')); await until('put away', () => p.holds === BARE); await sleep(700);
  if ((await has(p)).length !== 1) throw new Error('the bat left the pockets though put away');
  // Picked up again at once (under a second, as seen on p11.202), and just after the server found it gone: the bat stays in
  // the hand and in the pockets, and nothing is ever sent to take it off (their game could take the one picked up).
  const kept = async (what) => {
    await sleep(2500);
    const b = await has(p); if (b.length !== 1 || !b[0].drawn) throw new Error(what + ': not one bat, out: ' + JSON.stringify(b));
    if (p.holds !== BAT) throw new Error(what + ': taken off the hand');
    if (p.given.some(g => g.startsWith('-') && g.includes(BAT))) throw new Error(what + ': asked to take the bat off: ' + p.given);
    if (p.events.slice(from).some(e => /isn't in your pockets/.test(JSON.stringify(e.args)))) throw new Error(what + ': told it is not theirs');
  };
  inv = await open(p); p.emit('xel:inv:use', slot(inv.player, 'bat')); await until('the bat in the hand', () => p.holds === BAT); await sleep(700);
  from = p.events.length; p.given.length = 0; toss(p); await sleep(400); pick(p); await kept('picked up at once');
  from = p.events.length; p.given.length = 0; toss(p); await sleep(1400); pick(p); await kept('picked up just after');
  // Thrown far, and picked up 5 s later 30 m from where it left the hand: theirs again.
  from = p.events.length; p.given.length = 0; toss(p); await sleep(300); p.move([530, 0, 10]); await sleep(5000); pick(p);
  await p.told(/Picked up/, from); await kept('picked up far away');
  p.move([500, 0, 10]); await sleep(500);
  inv = await open(p); p.emit('xel:inv:use', slot(inv.player, 'bat')); await until('put away', () => p.holds === BARE); await sleep(700);
  // Thrown, and put away at once, before the server looked: it doesn't come back, and no second bat comes.
  inv = await open(p); p.emit('xel:inv:use', slot(inv.player, 'bat')); await until('the bat in the hand', () => p.holds === BAT); await sleep(700);
  from = p.events.length; p.given.length = 0;
  toss(p); await sleep(150);
  p.emit('xel:inv:use', slot(p.inventory.player, 'bat'));
  await p.told(/left your hands/, from); await sleep(1500);
  if (p.given.includes(BAT)) throw new Error('a second bat was given: ' + p.given);
  if ((await has(p)).length) throw new Error('the bat is still in the pockets');
  // Another player picks it up: the item moves to them. The thrower picking up another copy has nothing: taken off.
  from = q.events.length; pick(q);
  await q.told(/Picked up/, from);
  bats = await has(q); if (bats.length !== 1 || !bats[0].drawn) throw new Error('ivy has not the bat: ' + JSON.stringify(bats));
  if ((await has(p)).length) throw new Error('hal has a bat too');
  from = p.events.length; pick(p);
  await until('the second claim taken off', () => p.holds === BARE); await p.told(/isn't in your pockets/, from);
  if ((await has(p)).length) throw new Error('a second claim gave a bat');
  // Nobody picks it up in time: it lies where it went, as an XEL pile.
  await sleep(1700); from = q.events.length; toss(q);
  await q.told(/left your hands/, from);
  const pile = await until('the bat on the ground at last', () => piles(q, from).at(-1)?.args[0].find(x => /Baseball bat/.test(x.prompt)), 45000);
  q.emit('xel:drop:take', pile.id); await until('the bat back', async () => (await has(q)).length === 1, 8000);
  // A game that can tell where it came to rest: an XEL pile there for everyone, once. Not further than a throw, not somebody else's.
  await sleep(1200); inv = await open(q); q.emit('xel:inv:use', slot(inv.player, 'bat')); await until('the bat in the hand', () => q.holds === BAT); await sleep(1700);
  from = q.events.length; const seen = p.events.length; toss(q);
  const said = await until('asked where it lies', () => q.events.slice(from).find(e => e.name === 'xel:body:slipped'));
  if (said.args[1] !== BAT) throw new Error('not the bat: ' + JSON.stringify(said.args));
  const at = q.at ?? [505, 0, 10]; const id = said.args[0];
  p.emit('xel:body:lies', id, at[0] + 3, at[1], 9); q.emit('xel:body:lies', id, at[0] + 400, at[1], 9); q.emit('xel:body:lies', id, 'x', 0, 9); await sleep(1200);
  if (piles(p, seen).length || piles(q, from).length) throw new Error('a pile by a wrong word');
  q.emit('xel:body:lies', id, at[0] + 3, at[1], 9); q.emit('xel:body:lies', id, at[0] + 3, at[1], 9);
  await until('out of sight in their game', () => q.events.slice(from).some(e => e.name === 'xel:body:hidden' && e.args[0] === id));
  const there = await until('the other sees it', () => piles(p, seen).at(-1)?.args[0].find(x => /Baseball bat/.test(x.prompt)));
  // Some steps aside: the platform shows nothing within two metres of the game's own one.
  const off = Math.hypot(there.x - at[0] - 3, there.y - at[1]);
  if (!(off > 2.1 && off < 2.3)) throw new Error('not some steps aside: ' + off);
  if (/×/.test(there.prompt)) throw new Error('two bats: ' + there.prompt);
  p.move([at[0] + 3, at[1], 10]); await sleep(700);
  p.emit('xel:drop:take', there.id); await until('the other has it', async () => (await has(p)).length === 1, 8000);
  if ((await has(q)).length) throw new Error('the thrower has one too');
  // Their game didn't find it: it lies near where it left the hand.
  await sleep(1200); inv = await open(p); p.emit('xel:inv:use', slot(inv.player, 'bat')); await until('the bat in the hand', () => p.holds === BAT); await sleep(1700);
  from = p.events.length; toss(p);
  const gone = await until('asked where it lies', () => p.events.slice(from).find(e => e.name === 'xel:body:slipped'));
  p.emit('xel:body:lies', gone.args[0]);
  const back = await until('the bat near them', () => piles(p, from).at(-1)?.args[0].find(x => /Baseball bat/.test(x.prompt)));
  p.emit('xel:drop:take', back.id); await until('the bat back again', async () => (await has(p)).length === 1, 8000);
  await p.leave(); await q.leave();
});

await test('a platform build that gives without drawing: the wheel fills and the hand stays as it was', async () => {
  const cat = wire(await s.join('cat', [200, 0, 10])); cat.emit('xel:hello:player', false, true);
  await until("cat's characters", () => cat.characters || cat.data); await cat.create('Cat', 'Moss'); await sleep(1500); cat.given.length = 0;
  const hands = []; const watch = setInterval(() => hands.push(cat.holds), 50);
  try {
    await s.run(`giveitem ${cat.id} pistol 1`, /./); await s.run(`giveitem ${cat.id} rifle 1`, /./); await s.run(`giveitem ${cat.id} bat 1`, /./);
    await until('both given, not drawn', () => cat.given.includes('g' + PISTOL) && cat.given.includes('g' + RIFLE), 15000);
    await sleep(1000);
  } finally { clearInterval(watch); }
  if (hands.some(h => h !== BARE)) throw new Error('something came to the hand: ' + [...new Set(hands)]);
  if (cat.given.some(w => w.includes(BAT))) throw new Error('the bat was given: ' + cat.given);
  if (cat.given.some(w => !w.startsWith('g') && !w.startsWith('-'))) throw new Error('not the new way: ' + cat.given);
  // Used, then put away: bare hands by "select", and it stays in the wheel.
  let inv = await open(cat); cat.emit('xel:inv:use', slot(inv.player, 'rifle')); await until('the rifle', () => cat.holds === RIFLE);
  await sleep(600); cat.given.length = 0; inv = await open(cat); cat.emit('xel:inv:use', slot(inv.player, 'rifle'));
  await until('bare hands, the new way', () => cat.holds === BARE && cat.given.includes('s' + BARE));
  if (cat.given.some(w => w.startsWith('-')) || !cat.wheel.has(RIFLE)) throw new Error('it left the wheel: ' + cat.given);
  await cat.leave();
});

await test('a short press of the wheel changes the hand each time, also while the one before is still under way', async () => {
  const dee = wire(await s.join('dee', [250, 0, 10])); dee.emit('xel:hello:player', false, true);
  await until("dee's characters", () => dee.characters || dee.data); await dee.create('Dee', 'Moss'); await sleep(1500);
  await s.run(`giveitem ${dee.id} pistol 1`, /./); await s.run(`giveitem ${dee.id} rifle 1`, /./);
  await until('both given', () => dee.given.includes('g' + PISTOL) && dee.given.includes('g' + RIFLE), 15000); await sleep(3500);
  let inv = await open(dee); dee.emit('xel:inv:use', slot(inv.player, 'rifle')); await until('the rifle', () => dee.holds === RIFLE); dee.emit('xel:inv:close'); await sleep(700);
  dee.slow = 500; dee.refused = 0; dee.given.length = 0; let out = true;
  // Spaced: one press, one change.
  for (let i = 0; i < 6; i++) { dee.emit('xel:inv:hand'); out = !out; const want = out ? RIFLE : BARE; await until(`press ${i + 1}: ${out ? 'taken' : 'put away'}`, () => dee.holds === want, 2500); await sleep(300); }
  // Quick ones: the hand ends as the last of them says.
  for (const [times, gap] of [[2, 150], [3, 150], [2, 300], [3, 300], [4, 250], [5, 400], [2, 600], [3, 700]]) {
    for (let i = 0; i < times; i++) { dee.emit('xel:inv:hand'); out = !out; await sleep(gap); }
    await sleep(3200); if (dee.holds !== (out ? RIFLE : BARE)) throw new Error(`${times} presses ${gap} ms apart: ${dee.holds}`);
  }
  if (dee.refused) throw new Error(`${dee.refused} asked while their game was busy`);
  // Only the rifle and bare hands were asked for. What a new character doesn't own is taken off for a while after it is made: not that.
  const odd = dee.given.filter(w => w !== RIFLE && w !== 's' + BARE && !(w.startsWith('-') && !w.includes(RIFLE) && !w.includes(PISTOL)));
  if (odd.length) throw new Error('something else was asked of the hand: ' + odd);
  await dee.leave();
});

await test('another character: the weapons of the one before are taken off, also when the game hands them to the new body', async () => {
  const RIFLE = '13a8dc79', PISTOL = '362c337e';
  const cat = await arrive('kit', 'Kit', [9, 0, 10]); await s.run(`giveitem ${cat.id} rifle 1`, /./); await s.run(`giveitem ${cat.id} pistol 1`, /./);
  await until('both in the wheel', () => cat.wheel.has(RIFLE) && cat.wheel.has(PISTOL) && cat.holds === BARE);
  cat.say('/logout'); await until('the list', () => cat.characters && !cat.data); await sleep(1100);
  await cat.create('Two', 'Moss');
  // The game gives the new body what the old one carried, a moment after it is made.
  await sleep(400); cat.wheel.add(RIFLE); cat.wheel.add(PISTOL);
  await until('the rifle taken off the new character', () => !cat.wheel.has(RIFLE), 8000);
  // The pistol can't be taken out of the wheel by the platform: picked there, it leaves the hand.
  await sleep(1700); const from = cat.events.length; cat.holds = PISTOL; cat.order({ do: 'hold', weapon: PISTOL });
  await until('out of the hand', () => cat.holds === BARE); await cat.told(/isn't in your pockets/, from);
  if (cat.given.slice(-3).includes(RIFLE)) throw new Error('handed out to the new character');
});

await test("with the wheel, a weapon picked up in the world leaves the hand and the wheel; the pockets' own stay", async () => {
  const p = await arrive('gus', 'Gus', [400, 0, 10]); await sleep(1500);
  await s.run(`giveitem ${p.id} pistol 1`, /./); await until('the pistol in the wheel', () => p.wheel.has(PISTOL), 15000); await sleep(1500);
  // A police officer's gun, taken in a fight: in the wheel and in the hand, and no item of this server is that weapon.
  const GUN = '1b06d571'; let from = p.events.length;
  p.wheel.add(GUN); p.holds = GUN; p.order({ do: 'hold', weapon: GUN });
  await until('the gun gone', () => !p.wheel.has(GUN) && p.holds === BARE);
  await p.told(/Only weapons in your pockets/, from);
  // A rifle off the ground: an item exists, but not in his pockets.
  from = p.events.length; p.wheel.add(RIFLE); p.holds = RIFLE; p.order({ do: 'hold', weapon: RIFLE });
  await until('the rifle gone', () => !p.wheel.has(RIFLE) && p.holds === BARE);
  // His own pistol stays, in the hand and in the wheel.
  from = p.events.length; p.holds = PISTOL; p.order({ do: 'hold', weapon: PISTOL }); await sleep(1500);
  if (p.holds !== PISTOL || !p.wheel.has(PISTOL)) throw new Error('his own pistol was taken: ' + p.given);
  if (p.events.slice(from).some(e => /pockets/.test(JSON.stringify(e.args)))) throw new Error('told about his own pistol');
  await p.leave();
});

await test('weapons.worldPickup: "xel" takes a bat of the world off; "melee" makes it an item, up to the limit; "all" a gun too', async () => {
  const CROWBAR = 'd39bacd9', CLUB = '0208ac5f', GRENADE = 'c24e18bf';
  const pick = (who, w) => { who.holds = w; who.order({ do: 'hold', weapon: w }); };
  const mine = async (who, name) => list((await open(who)).player).filter(i => i.name === name);
  const setting = async (text) => { appendFileSync(s.dir + '/resources/xel_core/config/config.luau', '\n' + text + '\n'); await restart(); };
  // "xel", the default: a bat lying in the map, nobody threw it: off the hand, no item.
  let p = await arrive('joe', 'Joe', [700, 0, 10]); await sleep(1500);
  let from = p.events.length; pick(p, BAT);
  await until('the bat taken off', () => p.holds === BARE); await p.told(/pockets/, from);
  if ((await mine(p, 'bat')).length) throw new Error('a bat item with "xel"');
  await p.leave();
  // "melee": a bat picked up is an item with a serial, out and in the hand, and in the staff log. A pistol is not.
  await setting('Config.weapons.worldPickup = "melee"\nConfig.weapons.worldPickupMax = 2');
  p = await arrive('kim', 'Kim', [700, 0, 10]); await sleep(16000); // after the sweeps of a new character, which take what isn't in the pockets
  const at = s.lines.length; from = p.events.length; pick(p, BAT);
  await p.told(/Picked up/, from); await s.line(/\[staff\] world: .*picked up a bat in the world/, 5000, at);
  let bats = await mine(p, 'bat'); if (bats.length !== 1 || !bats[0].drawn || !bats[0].metadata?.serial) throw new Error('not one bat, out, with a serial: ' + JSON.stringify(bats));
  await sleep(1700); if (p.holds !== BAT) throw new Error('taken off the hand');
  let inv = await open(p); p.emit('xel:inv:use', slot(inv.player, 'bat')); await until('put away', () => p.holds === BARE); await sleep(700);
  from = p.events.length; pick(p, PISTOL); await until('the pistol taken off', () => p.holds === BARE); await sleep(500);
  if ((await mine(p, 'pistol')).length) throw new Error('a pistol item with "melee"');
  pick(p, CROWBAR); await until('the crowbar an item', async () => (await mine(p, 'crowbar')).length === 1);
  inv = await open(p); p.emit('xel:inv:use', slot(inv.player, 'crowbar')); await until('put away', () => p.holds === BARE); await sleep(700);
  // Over `worldPickupMax`: off the hand, told why.
  from = p.events.length; pick(p, CLUB);
  await p.told(/picked up enough weapons/, from); await until('the club taken off', () => p.holds === BARE);
  if ((await mine(p, 'golfclub')).length) throw new Error('a third one with a limit of 2');
  await p.leave();
  // "all": a pistol too. A throwable never.
  await setting('Config.weapons.worldPickup = "all"');
  p = await arrive('lou', 'Lou', [700, 0, 10]); await sleep(16000); // after the sweeps of a new character, which take what isn't in the pockets
  from = p.events.length; pick(p, PISTOL);
  await p.told(/Picked up/, from); await sleep(1700);
  if ((await mine(p, 'pistol')).length !== 1 || p.holds !== PISTOL) throw new Error('not the pistol as an item, in the hand');
  pick(p, GRENADE); await until('the grenade taken off', () => p.holds === BARE); await sleep(500);
  if ((await mine(p, 'grenade')).length) throw new Error('a throwable made an item');
  await p.leave();
});

await test('a throwable: its rounds first, then the hand; one the game had not yet, once they are in; an old request gives nothing', async () => {
  const GRENADE = 'c24e18bf', PISTOL = '362c337e';
  const p = await arrive('gil', 'Gil', [860, 0, 10]); await sleep(2100); p.emit('xel:hello:player', false, true); await sleep(300); await s.run(`giveitem ${p.id} grenade 2`, /./); await sleep(1500);
  const mine = async (who, name) => list((await open(who)).player).filter(i => i.name === name);
  const use = async () => { p.given.length = 0; const slot = (await mine(p, 'grenade'))[0].slot; const from = p.events.length; p.emit('xel:inv:use', slot); return (await p.next('xel:rounds:stock', () => true, 4000, from)).args; };
  let [hash, n] = await use(); if (hash !== GRENADE || n !== 2) throw new Error(`${hash} ${n}`);
  if (p.given.includes(GRENADE)) throw new Error('in the hand before its rounds');
  p.emit('xel:rounds:stocked', GRENADE); await until('in the hand', () => p.holds === GRENADE, 700);
  // Used again, it goes, and stays in the pockets.
  await sleep(600); p.emit('xel:inv:use', (await mine(p, 'grenade'))[0].slot); await until('away', () => p.holds !== GRENADE, 5000);
  if ((await mine(p, 'grenade'))[0].count !== 2) throw new Error('one is missing');
  // Never confirmed by the game the first time: asked for again, once.
  await sleep(1000); p.mute = new Set([GRENADE]); p.order({ do: 'hold', weapon: BARE }); p.holds = BARE; await sleep(600);
  await use(); for (let i = 0; i < 4; i++) { p.emit('xel:rounds:stocked', GRENADE); await sleep(150); }
  const asked = p.given.filter(g => g === GRENADE || g === 's' + GRENADE); if (asked.join() !== `${GRENADE},s${GRENADE}`) throw new Error(asked.join());
  p.emit('xel:rounds:stocked', PISTOL); await sleep(300); if (p.given.some(g => g.includes(PISTOL))) throw new Error('a pistol out of nowhere');
  await p.leave();
});

// Seen in the game once, the first time of a session: 4 grenades in the hand for 2 in the pockets, and two throws for nothing.
await test('more throwables in the game than in the pockets: their game is told the right count again, and each throw takes one', async () => {
  const GRENADE = 'c24e18bf';
  const p = await arrive('zoe', 'Zoe', [920, 0, 10]); await sleep(2100); await s.run(`giveitem ${p.id} grenade 2`, /./); await sleep(1500);
  const mine = async () => list((await open(p)).player).filter(i => i.name === 'grenade').reduce((n, i) => n + i.count, 0);
  p.emit('xel:inv:use', list((await open(p)).player).find(i => i.name === 'grenade').slot);
  p.order({ do: 'hold', weapon: GRENADE }); p.holds = GRENADE;
  await p.next('xel:rounds:count', a => a[0] === GRENADE && a[1] === 2, 6000);
  await sleep(700); const from = p.events.length;
  p.emit('xel:rounds:left', GRENADE, 4);
  await p.next('xel:rounds:count', a => a[0] === GRENADE && a[1] === 2, 3000, from);
  if (await mine() !== 2) throw new Error('the pockets changed');
  await sleep(700); p.emit('xel:rounds:left', GRENADE, 1); await sleep(700);
  if (await mine() !== 1) throw new Error('a throw that takes none');
  // A game that holds 5 at most: with 8 in the pockets, the other three are still there, not thrown.
  let at = p.events.length;
  await s.run(`giveitem ${p.id} grenade 7`, /./); await p.next('xel:rounds:count', a => a[1] === 8, 4000, at);
  await sleep(700); p.emit('xel:rounds:left', GRENADE, 5, 5); await sleep(700);
  if (await mine() !== 8) throw new Error(`${await mine()} left of 8, none thrown`);
  at = p.events.length; p.emit('xel:rounds:left', GRENADE, 4, 5); await sleep(700);
  if (await mine() !== 7) throw new Error(`${await mine()} left of 8, one thrown`);
  await p.next('xel:rounds:count', a => a[1] === 7, 4000, at); // filled up from the pockets
  await p.leave();
});

// Seen in the game on build 215, once in five: the rounds go in before the grenade comes to the hand, and their game says 5 while
// XEL still has the 2 of last time in mind. "Back to 2" cost the player the three picked up meanwhile.
await test('more throwables picked up while it is put away: their game says so first, and none is lost', async () => {
  const GRENADE = 'c24e18bf';
  const p = await arrive('ivo', 'Ivo', [940, 0, 10]); await sleep(2100); await s.run(`giveitem ${p.id} grenade 2`, /./); await sleep(1500);
  const mine = async () => list((await open(p)).player).filter(i => i.name === 'grenade').reduce((n, i) => n + i.count, 0);
  const hold = what => { p.order({ do: 'hold', weapon: what }); p.holds = what; };
  p.emit('xel:inv:use', list((await open(p)).player).find(i => i.name === 'grenade').slot); hold(GRENADE);
  await p.next('xel:rounds:count', a => a[0] === GRENADE && a[1] === 2, 6000); await sleep(600);
  hold(BARE); await sleep(1500); await s.run(`giveitem ${p.id} grenade 3`, /./); await sleep(600);
  const from = p.events.length; hold(GRENADE); p.emit('xel:rounds:left', GRENADE, 5, 5);
  await sleep(2500); const told = p.events.slice(from).filter(e => e.name === 'xel:rounds:count' && e.args[0] === GRENADE).map(e => e.args[1]);
  if (!told.length || told.some(n => n !== 5)) throw new Error(`told ${told}`);
  p.emit('xel:rounds:left', GRENADE, 4, 5); await sleep(700); if (await mine() !== 4) throw new Error(`${await mine()} left of 5, one thrown`);
  await p.leave();
});

await test('a throwable that left the pockets while their game puts its rounds in: not in the hand', async () => {
  const GRENADE = 'c24e18bf';
  const p = await arrive('vic', 'Vic', [880, 0, 10]); await sleep(2100); p.emit('xel:hello:player', false, true); await sleep(300); await s.run(`giveitem ${p.id} grenade 1`, /./); await sleep(1500);
  const slot = list((await open(p)).player).find(i => i.name === 'grenade').slot, from = p.events.length;
  // Their game never says that the rounds are in: after a second it is given all the same, if it is still theirs.
  p.given.length = 0; p.emit('xel:inv:use', slot); await p.next('xel:rounds:stock', () => true, 4000, from);
  await s.run(`removeitem ${p.id} grenade 1`, /-1 grenade/); await sleep(2000);
  if (p.given.includes(GRENADE)) throw new Error('a grenade out of nowhere');
  await p.leave();
});

await test('with the wheel, a throwable has its rounds first whatever was in the hand, and a gun chosen after it stays', async () => {
  const GRENADE = 'c24e18bf', PISTOL = '362c337e', BAT = '29e48687', RIFLE = '13a8dc79';
  const p = await arrive('uma', 'Uma', [840, 0, 10]); await sleep(2100); p.emit('xel:hello:player', false, true); await sleep(300);
  // Its game puts the rounds in at once, and says so.
  const take = p.take.bind(p); let answers = true, stocks = 0;
  p.take = e => { take(e); if (e.name === 'xel:rounds:stock') { stocks++; if (answers) p.emit('xel:rounds:stocked', e.args[0]); } };
  for (const what of ['grenade 3', 'bat 1', 'pistol 1']) await s.run(`giveitem ${p.id} ${what}`, /./);
  await until('the pistol in the wheel', () => p.wheel.has(PISTOL), 15000); await sleep(4000);
  const use = async name => { p.emit('xel:inv:use', slot((await open(p)).player, name)); };
  // After a bat, which goes back to the pockets first.
  await use('bat'); await until('the bat', () => p.holds === BAT); await sleep(1700);
  stocks = 0; await use('grenade'); await until('the grenade', () => p.holds === GRENADE, 5000);
  if (stocks !== 1) throw new Error(`its rounds asked for ${stocks} times`);
  // A short press puts it away, and the next one takes the gun or the blade, not a grenade.
  await sleep(700); p.emit('xel:inv:hand'); await until('away', () => p.holds === BARE, 5000); await sleep(700);
  p.emit('xel:inv:hand'); await until('the last one', () => p.holds === BAT, 5000); await sleep(700);
  p.emit('xel:inv:hand'); await until('away too', () => p.holds === BARE, 5000); await sleep(1500);
  // While the wheel is being filled.
  stocks = 0; await s.run(`giveitem ${p.id} rifle 1`, /./); await until('the rifle on its way', () => p.wheel.has(RIFLE), 5000);
  await use('grenade'); await until('the grenade, once it is full', () => p.holds === GRENADE, 9000); if (stocks !== 1) throw new Error('without its rounds');
  // Put away, and a gun at once: the gun comes.
  await sleep(1000); await use('grenade'); await sleep(520); await use('pistol'); await until('the pistol', () => p.holds === PISTOL, 6000);
  // A game slow to say that the rounds are in: the gun taken meanwhile isn't pushed out by the grenade.
  await sleep(1000); answers = false; await use('grenade'); await sleep(600); p.holds = BARE; p.order({ do: 'hold', weapon: BARE }); await sleep(100); await use('pistol');
  await until('the pistol again', () => p.holds === PISTOL, 5000); p.emit('xel:rounds:stocked', GRENADE); await sleep(1500);
  if (p.holds !== PISTOL) throw new Error('the grenade came over it');
  await p.leave();
});

await test('two of the same weapon: only the one taken out is marked as out', async () => {
  const p = await arrive('max', 'Max', [900, 0, 10]); await sleep(1500);
  await s.run(`giveitem ${p.id} pistol 2`, /./); await sleep(800);
  let inv = await open(p);
  const pistols = () => list(inv.player).filter(i => i.name === 'pistol').sort((a, b) => a.slot - b.slot);
  if (pistols().length !== 2) throw new Error('not two pistols: ' + JSON.stringify(pistols()));
  const second = pistols()[1].slot;
  p.emit('xel:inv:use', second); await sleep(1500);
  inv = await open(p);
  const out = pistols().filter(i => i.drawn);
  if (out.length !== 1 || out[0].slot !== second) throw new Error('not only the second one out: ' + JSON.stringify(pistols()));
  await p.leave();
});

await test('weapons.loose: a thing without an item stays in the hand and hits; bullets of one never do; a listed one still goes', async () => {
  const BOTTLE = '0b0771e5', RIFLE_ = '13a8dc79'; // the first: a number no list has
  appendFileSync(s.dir + '/resources/xel_core/config/config.luau', '\nConfig.weapons.worldPickup = "xel"\nConfig.weapons.loose = true\n'); await restart();
  const p = await arrive('mia', 'Mia', [900, 0, 10]), q = await arrive('ned', 'Ned', [901, 0, 10]); await sleep(1500);
  const at = s.lines.length, from = p.events.length;
  p.holds = BOTTLE; p.order({ do: 'hold', weapon: BOTTLE }); await s.line(/holds a thing without an item.*0b0771e5/, 5000, at); await sleep(2000);
  if (p.holds !== BOTTLE) throw new Error('taken off the hand');
  if (p.events.slice(from).some(e => /pockets/.test(JSON.stringify(e.args)))) throw new Error('told that it is gone');
  let hits = q.events.length; const landed = () => q.events.slice(hits).some(e => e.event === 'impact');
  p.order({ do: 'hit', target: q.id, weapon: BOTTLE, kind: 'melee' }); await until('the bottle to land', landed);
  // It could be a gun nobody listed: its bullets do nothing, though `blockUnknown` is off.
  await sleep(300); hits = q.events.length; p.order({ do: 'hit', target: q.id, weapon: BOTTLE }); await sleep(700);
  if (landed()) throw new Error('a bullet of a gun without an item');
  hits = q.events.length; p.order({ do: 'hit', target: q.id, weapon: BOTTLE, kind: 'explosion' }); await sleep(700);
  if (landed()) throw new Error('an explosion of a thing without an item');
  // A weapon the server has an item for is as before: off the hand.
  p.holds = RIFLE_; p.order({ do: 'hold', weapon: RIFLE_ }); await until('the rifle taken off', () => p.holds === BARE);
  if (s.lines.slice(at).filter(l => /without an item/.test(l)).length !== 1) throw new Error('said more than once');
  await p.leave(); await q.leave();
});

await test('without the wheel, the default: a bat thrown leaves the pockets too, and only who may pick it up has the game\'s own key', async () => {
  appendFileSync(s.dir + '/resources/xel_core/config/config.luau', '\nConfig.weapons.wheel = false\nConfig.weapons.loose = false\n'); await restart();
  const p = await arrive('oda', 'Oda', [1100, 0, 10]), far = await arrive('pia', 'Pia', [1400, 0, 10]); const came = Date.now();
  await s.run(`giveitem ${p.id} bat 1`, /./); await s.run(`giveitem ${p.id} pistol 1`, /./);
  await sleep(Math.max(0, came + 16000 - Date.now())); // after the sweeps of a new character
  const bats = async () => list((await open(p)).player).filter(i => i.name === 'bat');
  const use = async (name) => p.emit('xel:inv:use', slot((await open(p)).player, name));
  const hand = (w) => { p.holds = w; p.order({ do: 'hold', weapon: w }); };
  const may = (who) => who.events.findLast(e => e.name === 'xel:body:pickup')?.args[0] === true;
  await use('bat'); await until('the bat in the hand', () => p.holds === BAT); await sleep(700);
  if (may(p)) throw new Error('may pick weapons up before any was thrown');
  let from = p.events.length; p.given.length = 0; hand(BARE);
  await p.told(/left your hands. Pick it up again/, from);
  if ((await bats()).length) throw new Error('the bat is still in the pockets');
  await until('the key given back to the thrower', () => may(p)); if (may(far)) throw new Error('given to who is far away');
  // A pistol out meanwhile: the bat picked up is the one out, and the pistol goes back to the pockets.
  await use('pistol'); await until('the pistol in the hand', () => p.holds === PISTOL); await sleep(700);
  from = p.events.length; hand(BAT); await p.told(/Picked up/, from);
  let mine = list((await open(p)).player).filter(i => i.drawn).map(i => i.name).join();
  if (mine !== 'bat' || (await bats()).length !== 1) throw new Error('not one bat, alone out: ' + mine);
  await until('the key taken away again', () => !may(p)); if (p.given.includes(BAT)) throw new Error('a second bat was given');
  await sleep(700); if (p.holds !== BAT) throw new Error('taken off the hand');
  // Put away by XEL: it stays in the pockets.
  await use('bat'); await until('put away', () => p.holds === BARE); await sleep(1500); if ((await bats()).length !== 1) throw new Error('put away, and gone');
  // Thrown, and another weapon used before the server looked: it doesn't come back.
  const pistol = slot((await open(p)).player, 'pistol');
  await use('bat'); await until('the bat again', () => p.holds === BAT); await sleep(700);
  hand(BARE); await sleep(120); p.emit('xel:inv:use', pistol); await until('the pistol', () => p.holds === PISTOL); await sleep(1500);
  if ((await bats()).length) throw new Error('back in the pockets as another weapon came');
  await p.leave(); await far.leave();
});

await test('no script error in all of this', async () => {
  const bad = s.lines.filter(l => /error:|stack|attempt to/i.test(l)); if (bad.length) throw new Error(bad.slice(0, 5).join('\n'));
});
await s.remove();
finish();
