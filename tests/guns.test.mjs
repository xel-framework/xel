/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The guns and their rounds: what the platform holds since build 197, what an older one can (its functions hidden from the core),
// and the rounds from the pockets to the gun and back after leaving, on both. `node tests/guns.test.mjs [part of a name]`
import { Server, test, finish, until, sleep } from './harness.mjs';

const BARE = '5595784f', ES9 = '362c337e', LAIRD = '13a8dc79', K17 = '5875b5dc';
// `newer`: the server as it is, with `set_ammo` and `select_weapon`: every gun, and a wheel filled by giving only. Else both
// are hidden from the core, as on p11.201 (build 196).
// `kept`: the game's own rounds stay (`weapons.groundRounds`).
const start = async (newer, kept = true) => { const s = await new Server({
  ours: ['xel_core', 'xel_shops'], config: 'Config.debug = true\nConfig.weapons.wheel = true\nConfig.start.money = { cash = 500000, bank = 0, dirty = 0 }\nConfig.weapons.groundRounds = ' + kept,
  files: newer ? {} : {
    'xel_core/server/util.luau': t => { const n = t.replace('type(set_ammo) == "function"', 'false'); if (n === t) throw new Error('moreGuns'); return n; },
    'xel_core/server/weapons.luau': t => { const n = t.replace('type(select_weapon) == "function"', 'false'); if (n === t) throw new Error('ways'); return n; },
  },
}).start(); await s.line(/XEL .* ready/); return s; };
// A player whose game does as it is told. A new body's gun has 30 rounds in it, and takes 100. `exact`: the count can go down.
const wire = (p, newer) => {
  p.holds = BARE; p.given = []; p.gun = {}; p.newer = newer; p.lists = []; p.order({ do: 'hold', weapon: BARE });
  const take = p.take.bind(p), kind = h => (h === ES9 || h === K17 ? 'pistol' : h === LAIRD ? 'sniper' : h);
  p.rounds = () => p.gun[kind(p.holds)]; p.counting = new Set();
  p.hold = w => { p.holds = w; if (w !== BARE) p.gun[kind(w)] ??= 30; p.order({ do: 'hold', weapon: w }); };
  p.seq = null; p.left = low => p.emit('xel:rounds:left', p.holds, p.rounds(), 100, ...(p.seq == null ? [] : low == null ? [p.seq] : [p.seq, low]));
  p.shoot = n => { p.gun[kind(p.holds)] -= n; if (p.counting.has(p.holds)) p.left(); };
  // The game puts some in by itself: off a dead person, off the ground.
  p.finds = n => { const had = p.rounds(); p.gun[kind(p.holds)] += n; p.left(had); };
  p.take = e => {
    take(e); const a = e.args;
    // "give" puts it in the wheel and leaves the hand as it is.
    if (e.name === 'weapons:apply') { p.given.push(a[0]); p.lists.push(a[1]); if (a[2] !== 'give') setTimeout(() => p.hold(a[0]), 60); }
    if (e.name === 'xel:body:disarm' && a[0].includes(p.holds)) p.hold(BARE);
    if (e.name === 'xel:body:putaway' && p.holds === a[0]) p.hold(BARE);
    if (e.name === 'xel:rounds:ask') p.emit('xel:rounds:have', a[0], p.rounds() ?? false, p.rounds() == null ? false : 100);
    if (e.name === 'xel:rounds:forget') p.counting = new Set();
    if (e.name === 'xel:rounds:count' && a[3] != null) {
      const k = kind(a[0]); if (p.holds !== a[0] && p.gun[k] == null) return;
      p.seq = a[3]; if (typeof a[1] === 'number' && !(a[4] && p.gun[k] > a[1])) p.gun[k] = a[1];
      p.counting.add(a[0]); setTimeout(() => { if (p.holds === a[0]) p.left(); }, 600);
    } else if (e.name === 'xel:rounds:count' && p.holds === a[0]) { if (typeof a[1] === 'number') p.gun[kind(a[0])] = newer ? a[1] : Math.max(p.rounds(), a[1]); p.counting.add(a[0]); setTimeout(() => p.emit('xel:rounds:left', a[0], p.rounds()), 600); }
  };
  return p;
};
const list = box => Object.values(box?.items ?? {}), slot = (box, name) => list(box).find(i => i.name === name)?.slot, count = (box, name) => list(box).filter(i => i.name === name).reduce((n, i) => n + i.count, 0);
const open = async p => { p.emit('xel:inv:close'); p.inventory = null; await sleep(350); p.emit('xel:inv:open'); await until('the pockets', () => p.inventory?.player); return p.inventory.player; };
const use = async (p, name) => { const at = slot(await open(p), name); if (!at) throw new Error('no ' + name); await sleep(400); p.emit('xel:inv:use', at); };
const told = async (p, pattern, act) => { const from = p.events.length; await act(); return p.told(pattern, from); };
const left = p => p.data.metadata.rounds ?? {};
// The newer game says in its hello that it can give only, and select only.
const join = async (s, name, newer) => {
  const p = wire(await s.join(name), newer);
  if (!newer) { await p.hello(); return p; }
  p.emit('xel:hello:player', false, true); await until(name + "'s characters", () => p.characters || p.data); return p;
};

// A gun shop at their feet, opened by them.
const arms = async (s, p) => {
  await s.run(`setgroup ${p.id} owner`, /now in the group owner/); let from = p.events.length; p.say('/place add shop arms Arms'); const id = (await p.told(/^place (\d+):/, from)).match(/\d+/)[0]; from = p.events.length; p.say(`/place set ${id} stock guns`); await p.told(/= /, from);
  const place = await until('the place', () => p.places?.find(x => x.type === 'shop')); p.move([place.x, place.y, place.z]); await sleep(300); p.ui = {}; p.emit('xel:place:use', place.id);
  return until('the shop', () => p.ui.kind === 'menu' && p.ui);
};

let s, ann;
// What is put in a gun and what is left in it, for `ann`, who has an ES9 pistol: on an older server and on this one.
const loading = async (newer, on = '') => {
  await test(on + 'rounds go into the gun in the hand, as many as it takes, and only into the right one', async () => {
    await s.run(`giveitem ${ann.id} ammo_pistol 90`, /./); await s.run(`giveitem ${ann.id} ammo_sniper 20`, /./); await until('empty hands', () => ann.holds === BARE);
    await told(ann, /Take the gun they are for/, () => use(ann, 'ammo_pistol'));
    await use(ann, 'pistol'); await until('in the hand', () => ann.holds === ES9); await until('counted', () => left(ann).pistol === 30); await told(ann, /Take the gun they are for/, () => use(ann, 'ammo_sniper'));
    await told(ann, /70 rounds loaded/, () => use(ann, 'ammo_pistol')); await until('full', () => ann.rounds() === 100);
    const box = await open(ann); if (count(box, 'ammo_pistol') !== 20 || count(box, 'ammo_sniper') !== 20) throw new Error(JSON.stringify(list(box)));
    await told(ann, /takes no more/, () => use(ann, 'ammo_pistol')); if (count(await open(ann), 'ammo_pistol') !== 20) throw new Error('paid for nothing');
  });
  await test(on + 'what is shot is counted, and a game that says it has more changes nothing', async () => {
    ann.shoot(15); await until('85 left', () => left(ann).pistol === 85); await sleep(600); ann.emit('xel:rounds:left', ES9, 9000); await sleep(600);
    for (const a of [[ES9, -5], [ES9, 1.5], [ES9, 'x'], [null, 3], ['zz', 3], [LAIRD, 3], []]) { ann.emit('xel:rounds:left', ...a); await sleep(550); }
    if (left(ann).pistol !== 85 || left(ann).sniper != null) throw new Error(JSON.stringify(left(ann)));
  });
  await test(on + 'after leaving, the gun has what it had: filled up from what the game gives', async () => {
    await ann.leave(); ann = await join(s, ann.name, newer); if (!ann.data) await ann.select(0); await until('empty hands again', () => ann.given.includes(ES9) && ann.holds === BARE);
    await use(ann, 'pistol'); await until('85 again', () => ann.holds === ES9 && ann.rounds() === 85);
  });
};

s = await start(false);
await test('every gun and all rounds are items, with a name, a number of their own and nothing twice', async () => {
  ann = await join(s, 'ann', false); await ann.create('Ann', 'Moss');
  const items = ann.shared.items, guns = Object.values(items).filter(i => i.weapon), rounds = Object.values(items).filter(i => i.name.startsWith('ammo_'));
  if (rounds.length !== 12 || !rounds.every(i => i.stack && i.usable && i.weight > 0)) throw new Error('rounds: ' + rounds.length);
  const waiting = guns.filter(i => i.soon); if (waiting.length !== 53 || items.pistol.soon || items.rifle.soon) throw new Error('waiting: ' + waiting.length);
  if (new Set(waiting.map(i => i.label)).size !== 53 || items.pistol.label !== 'ES9 pistol' || items.rifle.label !== 'Laird 350 sniper rifle') throw new Error('labels');
});
await test('p11.201: a gun it cannot hold is carried, refused in the hand, and left out of the wheel', async () => {
  await s.run(`giveitem ${ann.id} pistol_k17 1`, /./); await s.run(`giveitem ${ann.id} pistol 1`, /./);
  await until('the one that works', () => ann.given.includes(ES9)); await told(ann, /can't put that gun in a hand yet/, () => use(ann, 'pistol_k17'));
  if (ann.given.includes(K17)) throw new Error('it was handed out'); if (!slot(await open(ann), 'pistol_k17')) throw new Error('it is gone');
});
await loading(false, 'p11.201: ');
await test('the gun shop sells what can be held, and rounds by the number', async () => {
  const ui = await arms(s, ann); const seen = JSON.stringify(ui.def.items.map(i => i.label));
  if (/K17|Heathen/.test(seen)) throw new Error('one nobody could hold: ' + seen); if (!/Rounds|rounds/.test(seen)) throw new Error(seen); await ann.shut();
});
await test('/admin: guns and rounds are a line each when giving an item, so the rest stays on one page', async () => {
  ann.say('/admin'); await ann.choose('^Players'); await ann.choose('^Ann'); await ann.choose('^Pockets'); const ui = await ann.choose('^Give an item');
  const list = await until('the items', () => ann.ui.kind === 'menu' && ann.ui); const labels = list.def.items.map(i => i.label);
  if (labels[0] !== 'Guns' || labels[1] !== 'Rounds' || labels.length > 62 || labels.some(l => / pistol$|rounds$/i.test(l) && l !== 'Rounds')) throw new Error(labels.slice(0, 8).join(', ') + ' … ' + labels.length);
  await ann.choose('^Guns$'); const guns = await until('the guns', () => ann.ui.kind === 'menu' && ann.ui.def.title === 'Guns' && ann.ui); if (guns.def.items.length !== 55) throw new Error('guns: ' + guns.def.items.length);
  await ann.shut();
});
await test('no script error', async () => { const bad = s.errors(); if (bad.length) throw new Error(bad.slice(0, 4).join('\n')); });
await s.remove();

s = await start(true);
await test('build 197: every gun goes to the wheel, with the list its game asks for, and the count is exact', async () => {
  ann = await join(s, 'ann', true); await ann.create('Ann', 'Moss'); if (Object.values(ann.shared.items).some(i => i.soon)) throw new Error('some still wait');
  await s.run(`giveitem ${ann.id} pistol_k17 1`, /./); await until('in the wheel, and the hand empty', () => ann.given.includes(K17) && ann.holds === BARE);
  const extra = ann.lists[ann.given.indexOf(K17)]; if (!Array.isArray(extra) || extra.length !== 53 || !extra.includes(K17) || extra.includes(ES9) || new Set(extra).size !== 53 || !extra.every(h => /^[0-9a-f]{8}$/.test(h))) throw new Error(JSON.stringify(extra));
  await use(ann, 'pistol_k17'); await until('counted', () => ann.holds === K17 && left(ann).pistol === 30); await sleep(700); ann.shoot(28); await until('two left', () => left(ann).pistol === 2);
  await ann.leave(); ann = await join(s, 'ann', true); if (!ann.data) await ann.select(0); await until('empty hands', () => ann.given.includes(K17) && ann.holds === BARE);
  await use(ann, 'pistol_k17'); await until('two, not thirty', () => ann.holds === K17 && ann.rounds() === 2);
});
await test('throwables: one item is one throw, as many in the hand as in the pockets, and each throw takes one', async () => {
  const FRAG = 'c24e18bf';
  await s.run(`giveitem ${ann.id} grenade 3`, /./);
  await use(ann, 'grenade');
  await until('three in the hand', () => ann.holds === FRAG && ann.rounds() === 3);
  if (count(await open(ann), 'grenade') !== 3) throw new Error('taken from the pockets on drawing');
  await sleep(1300); ann.shoot(1); // past the half second the server leaves between two counts
  await until('two left', async () => count(await open(ann), 'grenade') === 2);
  await s.run(`giveitem ${ann.id} grenade 2`, /./);
  await until('four in the hand', () => ann.rounds() === 4);
  await sleep(1300); ann.shoot(4);
  await until('none left', async () => count(await open(ann), 'grenade') === 0);
  await s.run(`giveitem ${ann.id} grenade 1`, /./); await sleep(1300);
  ann.emit('xel:rounds:left', FRAG, 9000); await sleep(700);
  if (count(await open(ann), 'grenade') !== 1) throw new Error('a game that says it has more changed something');
});
await test('a gun and grenades in the hand, moved to the bag and back, dropped and picked up: each in one place only, the gun with its number', async () => {
  const FRAG = 'c24e18bf', p = ann;
  // How many on them, in the bag they carry, and at their feet.
  const where = name => [count(p.inventory.player, name), count(p.inventory.other, name)].join();
  const all = async (name, want, what) => { try { await until(what, () => where(name) === want); } catch { throw new Error(`${what}: ${where(name)} instead of ${want}`); } };
  const move = async (from, to, name, n) => { await sleep(300); p.emit('xel:inv:move', from, slot(p.inventory[from], name), to, 0, n); };
  const number = side => list(p.inventory[side]).find(i => i.name === 'pistol_k17')?.metadata?.serial;
  await s.run(`giveitem ${p.id} duffelbag 1`, /./); await s.run(`giveitem ${p.id} grenade 2`, /./); // and the one of before
  await use(p, 'pistol_k17'); await until('the gun in the hand', () => p.holds === K17); await sleep(700);
  await open(p); await until('the bag', () => p.inventory.other); const serial = number('player'), rounds = left(p).pistol; if (!serial) throw new Error('no number');
  await move('player', 'other', 'pistol_k17', 1); await all('pistol_k17', '0,1', 'in the bag'); await until('out of the hand', () => p.holds === BARE, 5000); if (number('other') !== serial) throw new Error('another gun');
  await move('other', 'player', 'pistol_k17', 1); await all('pistol_k17', '1,0', 'on them again'); if (number('player') !== serial) throw new Error('another gun came back');
  await use(p, 'pistol_k17'); await until('in the hand again', () => p.holds === K17); await sleep(700); if (p.rounds() !== rounds) throw new Error(`${p.rounds()} rounds, not ${rounds}`);
  // Dropped out of the hand, and picked up.
  await open(p); await until('the bag', () => p.inventory.other); p.emit('xel:inv:drop', slot(p.inventory.player, 'pistol_k17'), 1); await all('pistol_k17', '0,0', 'on the ground'); await until('the hand empty', () => p.holds === BARE, 5000);
  const pile = await until('at their feet', () => p.events.findLast(e => e.name === 'xel:client:drops')?.args[0][0]); p.emit('xel:drop:take', pile.id); await sleep(700);
  await open(p); await until('the bag', () => p.inventory.other); await all('pistol_k17', '1,0', 'picked up'); if (number('player') !== serial) throw new Error('another gun picked up');
  // Grenades: the hand holds as many as are on them, whatever is moved.
  await use(p, 'grenade'); await until('three in the hand', () => p.holds === FRAG && p.rounds() === 3); await sleep(700);
  await open(p); await until('the bag', () => p.inventory.other);
  await move('player', 'other', 'grenade', 2); await all('grenade', '1,2', 'two in the bag'); await until('one in the hand', () => p.rounds() === 1);
  await sleep(1300); p.shoot(1); await all('grenade', '0,2', 'thrown: those of the bag stay');
  await move('other', 'player', 'grenade', 2); await all('grenade', '2,0', 'back'); await until('two in the hand', () => p.holds !== FRAG || p.rounds() === 2);
  await use(p, 'grenade'); await until('two in the hand', () => p.holds === FRAG && p.rounds() === 2); await sleep(700); await open(p); await until('the bag', () => p.inventory.other);
  await move('player', 'other', 'grenade', 2); await all('grenade', '0,2', 'all in the bag'); await until('none in the hand', () => p.holds !== FRAG || p.rounds() === 0);
  // A game that still says it threw one: it had none.
  await sleep(1300); p.emit('xel:rounds:left', FRAG, 0); await sleep(700); await all('grenade', '0,2', 'as many as before');
  // The one with nothing in it goes out of the hand, and they are there for what comes next as they were.
  await move('other', 'player', 'grenade', 2); await all('grenade', '2,0', 'and back'); await s.run(`removeitem ${p.id} grenade 2`, /./); await s.run(`removeitem ${p.id} duffelbag 1`, /./);
});
// The same rounds here, by someone whose only gun is the pistol.
const first = ann;
ann = await join(s, 'zoe', true); await ann.create('Zoe', 'Moss'); await s.run(`giveitem ${ann.id} pistol 1`, /./); await until('in the wheel', () => ann.given.includes(ES9));
await loading(true);
ann = first;
await test('the shop asks for the sort first, and one step back leads to it again', async () => {
  let ui = await arms(s, ann); if (ui.def.items.length !== 12) throw new Error(ui.def.items.map(i => i.label + ' ' + i.right).join(', '));
  await ann.choose('^Revolvers$'); ui = await until('them', () => ann.ui.kind === 'menu' && ann.ui.def.title === 'Revolvers' && ann.ui); if (ui.def.items.length !== 5 || !ui.def.items.some(i => i.label === 'Mustang .357 revolver')) throw new Error(JSON.stringify(ui.def.items)); await ann.shut();
});
await test('no script error there either', async () => { const bad = s.errors(); if (bad.length) throw new Error(bad.slice(0, 4).join('\n')); });
await s.remove();

const FREE = '47b0704e', gone = p => p.events.findLast(e => e.name === 'xel:client:init').args[0].hidePrompts;
await test("the game's rounds stay: its button that takes them off a shelf for nothing does too", async () => { if (gone(ann).includes(FREE)) throw new Error('hidden'); });
// `weapons.groundRounds` off, as it comes.
s = await start(true, false);
const here = async (n, what) => { await until(what, () => ann.rounds() === n && (left(ann).pistol ?? 0) === n, 4000).catch(() => { throw new Error(`${what}: ${ann.rounds()} in the gun, ${left(ann).pistol} written down, not ${n}`); }); };
await test("a gun comes empty: what the game puts in it isn't XEL's", async () => {
  ann = await join(s, 'ida', true); await ann.create('Ida', 'Moss'); await s.run(`giveitem ${ann.id} pistol 1`, /./); await until('in the wheel', () => ann.given.includes(ES9) && ann.holds === BARE);
  await use(ann, 'pistol'); await until('in the hand', () => ann.holds === ES9); await here(0, 'empty'); await sleep(1000);
});
await test("nobody sees the game's button that takes rounds off a gun shop's shelf for nothing", async () => { if (!gone(ann).includes(FREE) || !gone(ann).includes('9bc56c37')) throw new Error(JSON.stringify(gone(ann)).slice(0, 300)); });
await test('off a dead person: out of the gun again, and the ones XEL gave stay', async () => {
  ann.finds(6); await here(0, 'none of the six');
  await s.run(`giveitem ${ann.id} ammo_pistol 90`, /./); await told(ann, /90 rounds loaded/, () => use(ann, 'ammo_pistol')); await here(90, 'ninety'); await sleep(1000);
  ann.finds(6); await here(90, 'ninety again'); await sleep(1000);
  ann.shoot(10); await here(80, 'ten shot'); await sleep(1000);
  ann.gun.pistol -= 4; ann.finds(6); await here(76, 'four shot, then six found'); await sleep(1000);
});
await test('found and loaded in the same moment: only the loaded ones, all of them', async () => {
  await s.run(`giveitem ${ann.id} ammo_pistol 10`, /./); const at = slot(await open(ann), 'ammo_pistol'); await sleep(400);
  ann.gun.pistol += 6; ann.emit('xel:inv:use', at); await here(86, 'found first'); await sleep(1000);
  ann.shoot(20); await here(66, 'shot'); await s.run(`giveitem ${ann.id} ammo_pistol 10`, /./); const next = slot(await open(ann), 'ammo_pistol'); await sleep(400);
  ann.emit('xel:inv:use', next); ann.finds(6); await here(76, 'found while it loads'); await sleep(1000);
});
await test("a count read before XEL's last word takes nothing away", async () => {
  const old = ann.seq; await s.run(`giveitem ${ann.id} ammo_pistol 10`, /./); await told(ann, /10 rounds loaded/, () => use(ann, 'ammo_pistol')); await here(86, 'loaded'); await sleep(1000);
  ann.emit('xel:rounds:left', ES9, 75, 100, old); await sleep(1000); await here(86, 'still there');
});
await test('a changed game that claims more gets nothing, whatever it says with it', async () => {
  for (const a of [[400], [400, 100], [400, 100, 1e6], [400, 100, ann.seq, 900], [400, 100, 'x', 'y'], [400, 100, -1, -5]]) { ann.emit('xel:rounds:left', ES9, ...a); await sleep(1000); }
  await here(86, 'as before');
});
await test('in the wheel meanwhile, and after leaving: as many as before', async () => {
  ann.hold(BARE); ann.gun.pistol += 6; await sleep(500); await use(ann, 'pistol'); await until('in the hand', () => ann.holds === ES9); ann.left(); await here(86, 'found with empty hands'); await sleep(1000);
  await ann.leave(); ann = await join(s, 'ida', true); if (!ann.data) await ann.select(0); await until('empty hands', () => ann.given.includes(ES9) && ann.holds === BARE);
  await use(ann, 'pistol'); await until('in the hand', () => ann.holds === ES9); await here(86, 'back');
});
await test('no script error with the setting off', async () => { const bad = s.errors(); if (bad.length) throw new Error(bad.slice(0, 4).join('\n')); });
await s.remove();
finish();
