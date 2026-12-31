/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The pockets: few places and little weight, what is worn and carried weapons apart from them, the bag for the rest, and somebody
// who had more from before.
// `node tests/pockets.test.mjs [part of a name]`.
import { appendFileSync, writeFileSync } from 'node:fs';
import { crc32, deflateSync } from 'node:zlib';
import { join } from 'node:path';
import { Server, test, finish, until, sleep } from './harness.mjs';

// What other resources ask, through the SDK: each says what it was answered.
const ASK = `
local function say(what, ...)
	local out = {}
	for i = 1, select("#", ...) do
		out[i] = tostring((select(i, ...)))
	end
	print("t_said " .. what .. ": " .. table.concat(out, " "))
end
local function ask(name, fn)
	register_command("t_" .. name, function(_, args)
		XEL.thread(function()
			say(name, fn(XEL.getPlayer(tonumber(args[1])), args[2], tonumber(args[3]), args[4]))
		end)
	end)
end
ask("add", function(p, name, n) return p:addItem(name, n) end)
ask("take", function(p, name, n) return p:removeItem(name, n) end)
ask("fits", function(p, name, n) return p:canCarry(name, n) end)
ask("count", function(p, name) return p:itemCount(name) end)
ask("export", function(p, name) return call("xel_core", "getItemCount", p.source, name) end)
ask("buy", function(p, name, n, price) return p:buy({ { name = name, count = n, price = tonumber(price) } }, "cash", "test") end)
ask("sell", function(p, name, n) return p:exchange({ take = { { name = name, count = n } }, money = n }, "test") end)
ask("bagfirst", function(p, name, n) return p:exchange({ give = { { name = name, count = n } }, bag = true }, "test") end)
ask("hand", function(p, name, n, to) return p:giveItem(XEL.getPlayer(tonumber(to)), name, n) end)
-- That very stack, by its slot: the first one of that name in the pockets or in the bag. "wrong": slots and data that aren't it.
local function that(p, name, inBag)
	for _, item in p:getItems() do
		if item.name == name and (item.inBag == true) == inBag then
			return { slot = item.slot, metadata = item.metadata or {}, inBag = item.inBag }
		end
	end
	return nil
end
local function exactly(p, name, n, to, exact)
	return XEL.call("item.transfer", p.citizenid, XEL.getPlayer(tonumber(to)).citizenid, name, n, exact)
end
ask("exact", function(p, name, n, to) return exactly(p, name, n, to, that(p, name, false)) end)
ask("exactbag", function(p, name, n, to) return exactly(p, name, n, to, that(p, name, true)) end)
ask("wrong", function(p, name, n, to)
	local it, out = that(p, name, false) or that(p, name, true), {}
	for _, exact in { false, "x", {}, { slot = 9999 }, { slot = it.slot, inBag = not it.inBag, metadata = it.metadata }, { slot = it.slot, inBag = it.inBag, metadata = { other = 1 } } } do
		table.insert(out, tostring(select(2, exactly(p, name, n, to, exact))))
	end
	return table.concat(out, " ")
end)
ask("marked", function(p, name, n) return p:addItem(name, 1, { mark = n }) end)
ask("marks", function(p, name)
	local out = {}
	for _, item in p:getItems() do
		if item.name == name then
			table.insert(out, (item.inBag and "bag" or "pockets") .. "=" .. tostring(item.metadata and item.metadata.mark))
		end
	end
	return table.concat(out, ",")
end)
ask("remark", function(p, name, n)
	local it = that(p, name, true)
	local id = "player:" .. p.citizenid
	local wrong = select(2, XEL.call("inventory.setMetadata", id, it.slot, { mark = n }, { mark = 0 }, true))
	return tostring(wrong), XEL.call("inventory.setMetadata", id, it.slot, { mark = n }, it.metadata, true)
end)
-- The same thing asked for six times at once.
ask("race", function(p, name, _, to)
	local exact, yes, back = that(p, name, true) or that(p, name, false), 0, 0
	for _ = 1, 6 do
		XEL.thread(function()
			local ok = exactly(p, name, 1, to, exact)
			yes += ok and 1 or 0
			back += 1
		end)
	end
	while back < 6 do
		XEL.wait(20)
	end
	return yes
end)
ask("back", function(p, name, n) return XEL.call("item.giveBack", p.citizenid, name, n) end)
ask("swap", function(p, name, n) return p:exchange({ take = { { name = name, count = n } }, give = { { name = name, count = 1 } } }) end)
ask("worse", function(p, name, n) return p:exchange({ take = { { name = name, count = 1 } }, give = { { name = name, count = n } } }) end)
ask("list", function(p, name)
	local out = {}
	for _, item in p:getItems() do
		if item.name == name then
			table.insert(out, (item.inBag and "bag" or "pockets") .. "=" .. item.count)
		end
	end
	return table.concat(out, ",")
end)
-- By the slot it has in the bag, and only if it is still that very thing.
ask("slot", function(p, name, n)
	for _, item in p:getItems() do
		if item.name == name and item.inBag then
			local wrong = p:exchange({ take = { { name = name, count = n, slot = item.slot, inBag = true, metadata = { other = 1 } } } })
			return tostring(wrong), p:exchange({ take = { { name = name, count = n, slot = item.slot, inBag = true, metadata = item.metadata or {} } } })
		end
	end
end)
-- Several at the same moment: how many were answered yes.
ask("many", function(p, what, n, name)
	local yes, back = 0, 0
	for _ = 1, 6 do
		XEL.thread(function()
			local ok
			if what == "add" then
				ok = p:addItem(name, n)
			else
				ok = p:removeItem(name, n)
			end
			yes += ok and 1 or 0
			back += 1
		end)
	end
	while back < 6 do
		XEL.wait(20)
	end
	return yes
end)
-- Another bag in place of theirs, and in the same moment six times ten into it: how many were answered yes, and how many there are.
ask("fresh", function(p)
	XEL.call("inventory.remove", "player:" .. p.citizenid, "duffelbag", 1)
	p:addItem("duffelbag", 1)
	local yes, back = 0, 0
	for _ = 1, 6 do
		XEL.thread(function()
			local ok = p:addItem("scrap", 10)
			yes += ok and 1 or 0
			back += 1
		end)
	end
	while back < 6 do
		XEL.wait(20)
	end
	return yes, p:itemCount("scrap")
end)
`;

// A see-through picture of that size, as a program would save it.
function png(w, h) {
  const part = (kind, data) => {
    const body = Buffer.concat([Buffer.from(kind), data]), out = Buffer.alloc(body.length + 8);
    out.writeUInt32BE(data.length); body.copy(out, 4); out.writeUInt32BE(crc32(body), body.length + 4);
    return out;
  };
  const head = Buffer.alloc(13);
  head.writeUInt32BE(w); head.writeUInt32BE(h, 4); head[8] = 8; head[9] = 6;
  return Buffer.concat([Buffer.from('89504e470d0a1a0a', 'hex'), part('IHDR', head), part('IDAT', deflateSync(Buffer.alloc((w * 4 + 1) * h))), part('IEND', Buffer.alloc(0))]);
}
// Only what comes first in a WebP: its sizes. The server looks no further.
function webp(w, h) {
  const out = Buffer.alloc(40);
  out.write('RIFF'); out.writeUInt32LE(32, 4); out.write('WEBPVP8X', 8); out.writeUInt32LE(10, 16); out.writeUIntLE(w - 1, 24, 3); out.writeUIntLE(h - 1, 27, 3);
  return out;
}
const IMAGES = `
Config.items.bread.image = "bread.png"
Config.items.water.image = "Water.of-mine_2.webp"
Config.items.cola.image = "gone.png"
Config.items.beer.image = "https://example.com/beer.png"
Config.items.apple.image = "../fxmanifest.png"
Config.items.donut.image = "donut.svg"
Config.items.coffee.image = "wide.png"
Config.items.chips.image = "heavy.png"
Config.items.burger.image = "not.png"
Config.items.hotdog.image = "cut.png"
Config.items.soda.image = 7
Config.items.sandwich.image = "bread.png"
Config.itemImages = { pistol_k17 = "bread.png", sandwich = false, t_shell = "shell.png", nothing_such = "bread.png" }
`;
const s = new Server({
  ours: ['xel_core', 'xel_bag', 'xel_images'], config: 'Config.debug = true\nConfig.weapons.wheel = true',
  files: { 'xel_core/config/guns.luau': t => t + IMAGES, 'xel_bag/server.luau': t => `${t}${ASK}
XEL.registerItem("t_shell", { label = "Shell" })
XEL.registerItem("t_pearl", { label = "Pearl", image = "bread.png" })
XEL.registerItem("t_sand", { label = "Sand", image = "C:/sand.png" })
` },
});
const picture = (name, data) => writeFileSync(join(s.dir, 'resources/xel_images/images', name), data);
picture('bread.png', png(64, 64)); picture('Water.of-mine_2.webp', webp(300, 100)); picture('shell.png', png(8, 8));
picture('wide.png', png(1025, 10)); picture('heavy.png', Buffer.concat([png(8, 8), Buffer.alloc(256 * 1024)])); picture('not.png', 'a letter'); picture('cut.png', png(64, 64).subarray(0, 60));
picture('with space.png', png(8, 8)); picture('notes.psd', Buffer.from([0xff, 0xfe, 0]));
await s.start();
await s.line(/XEL .* ready/);
const ann = await s.join('ann', [0, 0, 10]);
await ann.hello();
await ann.create('Ann', 'Moss');
ann.emit('xel:hello:player', false, true);

const mine = () => ann.inventory?.player.items ?? [];
const all = name => mine().filter(i => i.name === name);
const give = (name, n = 1) => s.run(`giveitem ${ann.id} ${name} ${n}`, new RegExp(`\\+${n} ${name}|Too heavy|No room|full`, 'i'));

await test('pictures of the owner\'s own: the good ones are told to the games, the others said once with the item and the file', async () => {
  const image = () => Object.fromEntries(Object.entries(ann.shared.items).filter(([, i]) => i.image !== undefined).map(([name, i]) => [name, i.image]));
  const want = { bread: 'bread.png', pistol_k17: 'bread.png', t_pearl: 'bread.png', t_shell: 'shell.png', water: 'Water.of-mine_2.webp' };
  if (JSON.stringify(Object.entries(image()).sort()) !== JSON.stringify(Object.entries(want))) throw new Error(JSON.stringify(image()));
  const said = name => s.lines.filter(l => l.includes(`the item ${name} keeps its usual picture`));
  for (const [name, why] of Object.entries({ cola: /gone\.png: it isn't in/, beer: /is the name of a/, apple: /is the name of a/, donut: /is the name of a/, soda: /is the name of a/, t_sand: /is the name of a/,
    coffee: /wide\.png: 1025 x 10 pixels, more than 1024/, chips: /heavy\.png: 257 KB, more than 256/, burger: /not\.png: not a whole/, hotdog: /cut\.png: not a whole/ })) {
    if (said(name).length !== 1 || !why.test(said(name)[0])) throw new Error(`${name}: ${JSON.stringify(said(name))}`);
  }
  if (said('sandwich').length || said('bread').length) throw new Error('said of one that is as they want it');
  // Nothing of it goes with the pockets.
  const opened = JSON.stringify(ann.data ?? {});
  if (/bread\.png/.test(opened)) throw new Error('a picture in what a player carries');
});

await test('a picture that doesn\'t show in a game is said once, and only one that is in use', async () => {
  const from = s.lines.length;
  for (const file of ['bread.png', 'bread.png', 'gone.png', '../x', 5]) ann.emit('xel:page:image', file);
  await s.line(/images\/bread\.png doesn't show in a player's game/, 4000, from);
  await sleep(300);
  if (s.lines.slice(from).filter(l => /doesn't show/.test(l)).length !== 1) throw new Error(s.lines.slice(from).join('\n'));
});

await test('a file put right: xel_images alone started again is enough', async () => {
  picture('gone.png', png(32, 32)); picture('bread.png', 'broken');
  const from = s.lines.length;
  await s.run('refresh'); await s.run('restart xel_images');
  await until('the new one', () => ann.shared.items.cola.image === 'gone.png' && !ann.shared.items.bread.image);
  await s.line(/the item bread keeps its usual picture: bread\.png: not a whole/, 4000, from);
});

await test('six places and five kilos, and the page is told of the two rooms apart', async () => {
  ann.emit('xel:inv:open');
  await until('the inventory', () => ann.inventory);
  const p = ann.inventory.player;
  if (p.slots !== 6 || p.maxWeight !== 5000) throw new Error(JSON.stringify([p.slots, p.maxWeight]));
  if (p.rooms.map(r => `${r.name}:${r.first}:${r.slots}`).join() !== 'wear:1001:24,weapons:2001:14') throw new Error(JSON.stringify(p.rooms));
});

await test('five kilos and no more, without a bag', async () => {
  await s.run(`giveitem ${ann.id} scrap 9`, /Too heavy/);
  await sleep(200);
  if (all('scrap').length) throw new Error('taken all the same');
});
await test('a weapon and a bag take no place and no weight of the pockets', async () => {
  const before = ann.inventory.player.weight;
  await give('machete');
  await give('duffelbag');
  await until('both', () => all('machete').length && all('duffelbag').length);
  if (all('machete')[0].slot < 2001 || all('duffelbag')[0].slot < 1001 || all('duffelbag')[0].slot > 1024) throw new Error(JSON.stringify(mine()));
  if (ann.inventory.player.weight !== before) throw new Error(`${before} -> ${ann.inventory.player.weight}`);
});

await test('nothing goes from one room to another', async () => {
  const knife = all('machete')[0].slot;
  ann.emit('xel:inv:move', 'player', knife, 'player', 6, 1);
  ann.emit('xel:inv:move', 'player', all('duffelbag')[0].slot, 'player', 2003, 1);
  const water = mine().find(i => i.slot <= 6);
  ann.emit('xel:inv:move', 'player', water.slot, 'player', 1005, 1);
  ann.emit('xel:inv:move', 'player', water.slot, 'player', knife, 1);
  await sleep(400);
  if (all('machete')[0].slot !== knife || !mine().some(i => i.name === water.name && i.slot === water.slot)) throw new Error(JSON.stringify(mine()));
  ann.emit('xel:inv:move', 'player', knife, 'player', 2009, 1);
  await until('within its own room', () => all('machete')[0].slot === 2009);
});

const ask = async (what, ...args) => (await s.run(`t_${what} ${args.join(' ')}`, new RegExp(`t_said ${what}: (.*)`)))[1].trim().replace(/^true nil$/, 'true');
const eq = (got, want, what) => { if (got !== want) throw new Error(`${what}: ${got} instead of ${want}`); };
const inBag = async (p, name) => { const l = await ask('list', p.id, name); return +(/bag=(\d+)/.exec(l)?.[1] ?? 0); };
const inPockets = async (p, name) => [...(await ask('list', p.id, name)).matchAll(/pockets=(\d+)/g)].reduce((n, m) => n + +m[1], 0);

await test('what does not fit the pockets goes into the bag, counted with them', async () => {
  // Her pockets hold 1.7 kg.
  eq(await ask('fits', ann.id, 'scrap', 30), 'true', 'room for 30');
  eq(await ask('fits', ann.id, 'scrap', 34), 'nil too_heavy', 'room for 34');
  eq(await ask('add', ann.id, 'scrap', 34), 'nil too_heavy', '34, all or nothing');
  eq(await ask('count', ann.id, 'scrap'), '0', 'nothing of it');
  eq(await ask('add', ann.id, 'scrap', 10), 'true', 'ten');
  eq(await ask('list', ann.id, 'scrap'), 'pockets=3,bag=7', 'where they are');
  eq(await ask('count', ann.id, 'scrap'), '10', 'counted');
  eq(await ask('export', ann.id, 'scrap'), '10', 'counted by the export');
});

await test('taken from the pockets first, then the bag; more than there is, nothing', async () => {
  eq(await ask('take', ann.id, 'scrap', 11), 'nil not_enough_items', 'eleven');
  eq(await ask('take', ann.id, 'scrap', 2), 'true', 'two');
  eq(await ask('list', ann.id, 'scrap'), 'pockets=1,bag=7', 'after two');
  eq(await ask('sell', ann.id, 'scrap', 4), 'true', 'four sold');
  eq(await ask('list', ann.id, 'scrap'), 'bag=4', 'after four');
  eq(await ask('slot', ann.id, 'scrap', 1), 'nil true', 'by its slot in the bag');
  eq(await ask('bagfirst', ann.id, 'scrap', 1), 'true', 'the bag first');
  eq(await ask('list', ann.id, 'scrap'), 'bag=4', 'with bag = true');
  eq(await ask('take', ann.id, 'scrap', 4), 'true', 'the rest');
});

await test('a weapon in the bag is not counted nor taken, and a second bag goes nowhere', async () => {
  ann.emit('xel:inv:close'); await sleep(350); ann.emit('xel:inv:open');
  await until('the bag beside them', () => ann.inventory?.other);
  ann.emit('xel:inv:move', 'player', all('machete')[0].slot, 'other', 0, 1);
  await until('put away', () => !all('machete').length);
  eq(await ask('count', ann.id, 'machete'), '0', 'counted');
  eq(await ask('take', ann.id, 'machete', 1), 'nil not_enough_items', 'taken');
  eq(await ask('add', ann.id, 'duffelbag', 1), 'nil one_bag', 'a second bag');
});

await test('a purchase: what does not fit goes into the bag, paid once; without the money or the room nothing moves', async () => {
  const cash = () => ann.data.money.cash, before = cash();
  eq(await ask('buy', ann.id, 'scrap', 8, 5), '40', 'eight at 5');
  eq(await ask('list', ann.id, 'scrap'), 'pockets=3,bag=5', 'where they are');
  await until('40 less', () => cash() === before - 40);
  eq(await ask('buy', ann.id, 'scrap', 9, 5000), 'nil not_enough_money', 'too dear');
  eq(await ask('buy', ann.id, 'scrap', 40, 1), 'nil too_heavy', 'too much');
  await sleep(200);
  eq(await ask('count', ann.id, 'scrap'), '8', 'still eight');
  if (cash() !== before - 40) throw new Error(`${cash()} after two that failed`);
  eq(await ask('take', ann.id, 'scrap', 8), 'true', 'cleared');
});

let bob;
await test('to somebody else: out of pockets and bag, into theirs; without a bag refused', async () => {
  bob = await s.join('bob', [1, 0, 10]);
  await bob.hello();
  await bob.create('Bob', 'Reed');
  eq(await ask('add', ann.id, 'scrap', 10), 'true', 'ten for ann');
  eq(await ask('add', bob.id, 'scrap', 4), 'nil too_heavy', 'four for bob, who has no bag');
  eq(await ask('hand', ann.id, 'scrap', 4, bob.id), 'nil too_heavy', 'handed four');
  eq(await ask('list', ann.id, 'scrap'), 'pockets=3,bag=7', 'ann keeps all');
  eq(await ask('add', bob.id, 'duffelbag', 1), 'true', 'a bag for bob');
  eq(await ask('hand', ann.id, 'scrap', 8, bob.id), 'true', 'handed eight');
  eq(await ask('list', ann.id, 'scrap'), 'bag=2', 'what ann keeps');
  eq(await inPockets(bob, 'scrap') + ',' + await inBag(bob, 'scrap'), '3,5', 'what bob has');
  // By hand, from the page.
  bob.emit('xel:inv:open');
  const mineToo = await until("bob's pockets", () => bob.inventory?.player.items);
  await ask('take', ann.id, 'scrap', 2); await ask('add', ann.id, 'scrap', 3);
  bob.emit('xel:inv:give', mineToo.find(i => i.name === 'scrap').slot, 2, ann.id);
  await until('two more for ann, in her bag', async () => await ask('list', ann.id, 'scrap') === 'pockets=3,bag=2');
  eq(await ask('count', bob.id, 'scrap'), '6', 'bob has two fewer');
  await ask('take', ann.id, 'scrap', 5); await ask('take', bob.id, 'scrap', 6);
});

await test('one certain thing to somebody else: into full pockets it goes to their bag, without one it stays; out of a bag too', async () => {
  const [eve, fay] = await Promise.all(['eve', 'fay'].map(async (n, i) => { const p = await s.join(n, [10 + i, 0, 10]); await p.hello(); return p.create(n[0].toUpperCase() + n.slice(1), 'Reed'); }));
  const marks = p => ask('marks', p.id, 'phone');
  for (const p of [eve, fay]) await ask('take', p.id, 'phone', 1); // the one everybody starts with
  eq(await ask('marked', eve.id, 'phone', 1), 'true', 'the first'); eq(await ask('marked', eve.id, 'phone', 2), 'true', 'the second');
  // Six places taken: nothing goes in, nothing is lost.
  for (const n of ['water', 'bread', 'idcard', 'rope', 'lockpick', 'radio', 'bandage']) if (await ask('count', fay.id, n) === '0') await ask('add', fay.id, n, 1);
  eq(await ask('add', fay.id, 'phone', 1), 'nil no_room', 'her pockets are full');
  eq(await ask('exact', eve.id, 'phone', 1, fay.id), 'nil no_room', 'no bag');
  eq(await marks(eve), 'pockets=1,pockets=2', 'both still there'); eq(await marks(fay), '', 'none with her');
  eq(await ask('wrong', eve.id, 'phone', 1, fay.id), Array(6).fill('not_enough_items').join(' '), 'what isn\'t that thing');
  eq(await ask('exact', eve.id, 'phone', 2, fay.id), 'nil not_enough_items', 'more than there is in it');
  // With a bag: there, with what is written in it.
  eq(await ask('add', fay.id, 'duffelbag', 1), 'true', 'a bag');
  eq(await ask('exact', eve.id, 'phone', 1, fay.id), 'true', 'into the bag');
  eq(await marks(eve), 'pockets=2', 'the other one stays'); eq(await marks(fay), 'bag=1', 'where it is');
  // Something in the bag is written on there, and only while it is still that.
  eq(await ask('remark', fay.id, 'phone', 7), 'not_enough_items true', 'written'); eq(await marks(fay), 'bag=7', 'the bag\'s');
  // Out of the bag, into pockets with room.
  eq(await ask('wrong', fay.id, 'phone', 1, eve.id), Array(6).fill('not_enough_items').join(' '), 'what isn\'t that thing in the bag');
  eq(await ask('exactbag', fay.id, 'phone', 1, eve.id), 'true', 'out of the bag'); eq(await marks(eve) + ' ' + await marks(fay), 'pockets=7,pockets=2 ', 'back');
  // A stack too heavy for the pockets is shared between them and the bag, all of it or nothing.
  eq(await ask('add', ann.id, 'scrap', 10), 'true', 'ten for ann');
  const had = await inBag(ann, 'scrap');
  eq(await ask('exactbag', ann.id, 'scrap', had, eve.id), 'nil too_heavy', 'eve has no bag'); eq(await ask('count', ann.id, 'scrap'), '10', 'all still ann\'s');
  eq(await ask('exactbag', ann.id, 'scrap', had, fay.id), 'true', 'fay has one');
  eq([await ask('count', ann.id, 'scrap'), await ask('count', fay.id, 'scrap')].join(), [10 - had, had].join(), 'as many as before');
  // A weapon has places of its own, full pockets or not.
  await ask('add', eve.id, 'machete', 1); eq(await ask('exact', eve.id, 'machete', 1, fay.id), 'true', 'a weapon'); eq(await ask('count', fay.id, 'machete'), '1', 'on her');
  // Six at once: once.
  eq(await ask('exact', eve.id, 'phone', 1, fay.id), 'true', 'one for the bag'); eq(await ask('race', fay.id, 'phone', 1, eve.id), '1', 'how many said yes');
  eq((await marks(eve)).split(',').length + (await marks(fay) ? 1 : 0), 2, 'two phones as before');
  await ask('take', ann.id, 'scrap', 10 - had); await eve.leave(); await fay.leave();
});

await test('at once: never more than fits, never taken twice', async () => {
  // Six times ten: 33 fit, so three of them. Whoever is refused was refused whole.
  eq(await ask('many', ann.id, 'add', 10, 'scrap'), '3', 'added');
  eq(await ask('count', ann.id, 'scrap'), '30', 'after adding');
  eq(await ask('many', ann.id, 'take', 7, 'scrap'), '4', 'taken');
  eq(await ask('count', ann.id, 'scrap'), '2', 'after taking');
});

await test('a bag that is not in memory yet: read first, then all at once as before', async () => {
  await ask('take', ann.id, 'scrap', 2);
  await ask('add', ann.id, 'scrap', 12);
  const at = s.lines.length;
  await s.run('restart xel_core');
  await s.line(/XEL .* ready/, 10000, at);
  for (const p of [ann, bob]) { p.data = null; p.characters = null; await p.hello(); if (!p.data) await p.select(0); }
  await sleep(300);
  eq(await ask('list', ann.id, 'scrap'), 'pockets=3,bag=9', 'after a restart');
  eq(ann.data.items.scrap, 12, 'what her game is told');
  eq(await ask('many', ann.id, 'take', 5, 'scrap'), '2', 'taken');
  eq(await ask('count', ann.id, 'scrap'), '2', 'after taking');
  // A new bag: nothing has been read of it. The first two calls wait for it together.
  await ask('take', ann.id, 'scrap', 2);
  eq(await ask('fresh', ann.id), '3 30', 'into a new bag');
  await ask('take', ann.id, 'scrap', 30);
});

await test('a short press of the wheel: the weapon in its own room is taken, and put away', async () => {
  ann.inventory = null; ann.emit('xel:inv:open'); await until('open', () => ann.inventory); await give('machete');
  await until('the machete', () => all('machete')[0]?.slot >= 2001);
  ann.emit('xel:inv:hand'); await until('in the hand', () => all('machete')[0].drawn, 4000); await sleep(600);
  ann.emit('xel:inv:hand'); await until('put away', () => !all('machete')[0].drawn, 4000);
});

await test('ten to throw and no more', async () => {
  eq(await ask('add', ann.id, 'grenade', 10), 'true', 'ten'); eq(await ask('add', ann.id, 'grenade', 1), 'nil thrown_full', 'one more');
  await ask('take', ann.id, 'grenade', 10);
});

await test('a weapon from the ground goes on them, not in the bag', async () => {
  ann.emit('xel:inv:drop', all('machete')[0].slot, 1); await until('dropped', () => !all('machete').length);
  const pile = await until('at her feet', () => ann.events.findLast(e => e.name === 'xel:client:drops')?.args[0][0]);
  ann.emit('xel:drop:take', pile.id); await sleep(500); if (ann.ui?.kind) await ann.choose(/./).catch(() => {});
  await until('on her', () => all('machete')[0]?.slot >= 2001, 4000);
});

await test('given back though it is too much, and a deal that makes them lighter', async () => {
  const cat = await s.join('cat', [2, 0, 10]); await cat.hello(); await cat.create('Cat', 'Hill');
  const holds = async () => Number(await ask('count', cat.id, 'scrap'));
  eq(await ask('back', cat.id, 'scrap', 40), 'true', 'forty back, and she has no bag'); eq(await holds(), 40, 'all of it');
  eq(await ask('add', cat.id, 'scrap', 1), 'nil too_heavy', 'one more as usual');
  eq(await ask('swap', cat.id, 'scrap', 5), 'true', 'five for one of the same weight'); eq(await holds(), 36, 'after it');
  eq(await ask('worse', cat.id, 'scrap', 5), 'nil too_heavy', 'one for five');
  await cat.leave();
});

await test('more things than places, as somebody from before may have: all of it seen, it goes out, nothing more comes in', async () => {
  const dan = await s.join('dan', [400, 0, 10]); await dan.hello(); await dan.create('Dan', 'Hill'); dan.move([400, 0, 10]); await sleep(300);
  const names = ['scrap', 'water', 'burger', 'bandage', 'phone', 'rope', 'repairkit', 'lockpick', 'radio', 'fish'];
  const said = []; for (const n of names) said.push(n + ' ' + await ask('back', dan.id, n, 1));
  dan.emit('xel:inv:open'); await until(`the page (${said})`, () => dan.inventory);
  const seen = () => Object.values(dan.inventory.player.items).filter(i => i.slot < 1000);
  await until(`all of it: ${said}: ${JSON.stringify(seen().map(i => [i.name, i.slot]))}`, () => seen().length > 6); const n = seen().length, past = seen().find(i => i.slot > 6);
  if (!past) throw new Error('none past the places: ' + JSON.stringify(seen().map(i => [i.name, i.slot])));
  const other = names.find(x => !seen().some(i => i.name === x)) ?? 'parcel';
  const no = await ask('add', dan.id, other, 1); if (no === 'true') throw new Error(`${other} went in`);
  dan.emit('xel:inv:drop', past.slot, 1); await until('one out', () => seen().length === n - 1);
  await dan.leave();
});

await test('the bag on the ground: what is in it counts no more, and comes back with it', async () => {
  await ask('add', ann.id, 'scrap', 8);
  const bag = all('duffelbag')[0] ?? (ann.emit('xel:inv:open'), await until('the bag', () => all('duffelbag')[0]));
  ann.emit('xel:inv:drop', bag.slot, 1);
  await until('three left', async () => await ask('count', ann.id, 'scrap') === '3');
  eq(await ask('add', ann.id, 'scrap', 3), 'nil too_heavy', 'without the bag');
  await until('her game told', () => ann.data.items.scrap === 3);
  const pile = await until('the bag at her feet', () => ann.events.findLast(e => e.name === 'xel:client:drops')?.args[0][0]);
  ann.emit('xel:drop:take', pile.id);
  await ann.choose('Take the bag');
  await until('all of it again', async () => await ask('count', ann.id, 'scrap') === '8');
  await until('her game told', () => ann.data.items.scrap === 8);
});

await test('a weapon locker: weapons and their rounds, nothing else, with the bag beside it', async () => {
  appendFileSync(join(s.dir, 'resources/xel_bag/server.luau'), `
register_command("t_locker", function(_, w) XEL.thread(function() print("t_locker: " .. tostring(XEL.getPlayer(tonumber(w[1])):openStash("locker:test", { label = "Locker", slots = 10, maxWeight = 20000, only = "weapons" }))) end) end)
`);
  await s.run('restart xel_bag'); await sleep(600);
  await ask('take', ann.id, 'scrap', 8); await ask('add', ann.id, 'water', 1); if (!all('machete').length) await give('machete');
  ann.inventory = null;
  await s.run(`t_locker ${ann.id}`, /t_locker: true/);
  await until('the locker and the bag', () => ann.inventory?.other?.only === 'weapons' && ann.inventory.bag, 4000);
  const there = () => Object.values(ann.inventory.other?.items ?? {}).map(i => i.name).sort().join();
  ann.emit('xel:inv:move', 'player', mine().find(i => i.name === 'water').slot, 'other', 0, 1);
  await sleep(400);
  if (there()) throw new Error(`water went in: ${there()}`);
  ann.emit('xel:inv:move', 'player', all('machete')[0].slot, 'other', 0, 1);
  await until('the machete in', () => there() === 'machete');
  await give('ammo_pistol', 5);
  await until('rounds', () => all('ammo_pistol').length);
  ann.emit('xel:inv:move', 'player', all('ammo_pistol')[0].slot, 'other', 0, 5);
  await until('the rounds in', () => there() === 'ammo_pistol,machete');
  // Out of their pockets into the bag beside it, and back out of the locker.
  ann.emit('xel:inv:move', 'player', mine().find(i => i.name === 'water').slot, 'bag', 0, 1);
  await until('water in the bag', () => Object.values(ann.inventory.bag.items).some(i => i.name === 'water'));
  ann.emit('xel:inv:move', 'bag', Object.values(ann.inventory.bag.items).find(i => i.name === 'water').slot, 'other', 0, 1);
  await sleep(400);
  if (there() !== 'ammo_pistol,machete') throw new Error(`from the bag: ${there()}`);
  ann.emit('xel:inv:move', 'other', Object.values(ann.inventory.other.items).find(i => i.name === 'machete').slot, 'player', 0, 1);
  await until('the machete back', () => all('machete').length === 1 && there() === 'ammo_pistol');
});
await test('a picture for no item, and no xel_images: both are said', async () => {
  await s.run('stop xel_images');
  const from = s.lines.length;
  await s.run('restart xel_core', /XEL .* ready/);
  await s.line(/\d+ items have a picture of their own, but the resource xel_images isn't running/, 20000, from);
  await s.line(/Config\.itemImages: there is no item called nothing_such/, 1000, from);
});
await s.remove();
finish();
