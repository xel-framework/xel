/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Whose phone line it is: a lost SIM card replaced at a shop, the old one blocked, a line handed over, and phones and cards
// taken from somebody who can't stop it. With requests at once, crashes half way and people who try it on another's line.
// `node tests/phone_lines.test.mjs [part of a name]`
import { readFileSync, writeFileSync } from 'node:fs';
import { test, finish, until, sleep } from './harness.mjs';
import { boot, play, usePlace, useItem } from './cars.mjs';

const s = await boot({
  ours: ['xel_core', 'xel_emotes', 'xel_shops', 'xel_phone'],
  config: 'Config.start.items = {}',
  files: {
    'xel_phone/server_config.luau': t => t + '\nConfig.sim.replace.rate = { 500, 10 }\nConfig.theft.ms, Config.theft.pause = 500, 1\nConfig.reads = { 5000, 10 }\nConfig.contacts.pause = 2\n',
    // What the counter calls, asked directly: as if every menu could be got round.
    'xel_phone/server/sim.luau': t => t + `
provide("t_replace", function(source, number, times)
	for i = 1, times do
		XEL.thread(function()
			local ok, why = replace(XEL.getPlayer(source), number, "cash", function() return true end)
			print("t_done: " .. tostring(ok) .. " " .. tostring(why))
		end)
	end
end)
provide("t_far", function(source, number)
	XEL.thread(function() print("t_done: " .. tostring(select(2, replace(XEL.getPlayer(source), number, "cash", function() return false end)))) end)
end)
`,
  },
  probe: `
go("t_item", function(w) return XEL.getPlayer(tonumber(w[1])):addItem(w[2], 1, w[3] and json.decode(table.concat(w, " ", 3)) or nil) end)
go("t_stow", function(w) return XEL.getPlayer(tonumber(w[1])):stow(w[2], 1) end)
go("t_bagged", function(w)
	local text, name = table.concat(w, " ", 2):match("^(%b{}) ?(.*)$")
	return XEL.getPlayer(tonumber(w[1])):exchange({ give = { { name = if name == "" then "simcard" else name, count = 1, metadata = json.decode(text) } }, bag = true })
end)
go("t_give", function(w) return XEL.getPlayer(tonumber(w[1])):giveItem(XEL.getPlayer(tonumber(w[2])), w[3], 1) end)
go("t_take", function(w) return XEL.getPlayer(tonumber(w[1])):removeItem(w[2], 1) end)
go("t_cash", function(w) return XEL.getPlayer(tonumber(w[1])):setMoney("cash", tonumber(w[2])) end)
go("t_cuff", function(w) return XEL.getPlayer(tonumber(w[1])):setMeta("cuffed", w[2] == "true") end)
go("t_cards", function(w)
	local list = {}
	for _, item in XEL.getPlayer(tonumber(w[1])):getInventory().items do
		if item.name == "simcard" then table.insert(list, item.metadata or {}) end
	end
	return json.encode({ cards = list })
end)
go("t_pockets", function(w)
	local list = {}
	for _, item in XEL.getPlayer(tonumber(w[1])):getInventory().items do table.insert(list, { item.slot, item.name, item.count, item.metadata or 0 }) end
	return json.encode(list)
end)
go("t_inbag", function(w)
	local list = {}
	for _, item in XEL.getPlayer(tonumber(w[1])):getItems() do
		if item.inBag then
			local data = table.clone(item.metadata or {})
			data.name = item.name
			table.insert(list, data)
		end
	end
	return json.encode({ items = list })
end)
go("t_blue", function(w)
	local list = {}
	for _, item in XEL.getPlayer(tonumber(w[1])):getInventory().items do
		if item.name == "phone_blue" then table.insert(list, item.metadata.tint) end
	end
	return table.concat(list, " ")
end)
-- That very thing: from its slot, and only with the data it should have.
go("t_exact", function(w)
	local a, b = XEL.getPlayer(tonumber(w[1])), XEL.getPlayer(tonumber(w[2]))
	local out = {}
	for _, item in a:getInventory().items do
		if item.name == "phone_blue" then
			for _, exact in { { slot = item.slot, metadata = { tint = 99 } }, { slot = 9999 }, { slot = "x" }, {} } do
				table.insert(out, tostring(select(2, XEL.call("item.transfer", a.citizenid, b.citizenid, "phone_blue", 1, exact))))
			end
			return table.concat(out, " ")
		end
	end
end)
go("t_stash", function(w) return XEL.getPlayer(tonumber(w[1])):openStash("t_boot", { label = "Boot", slots = 10, weight = 50000 }) end)
go("t_shop", function() return XEL.addPlace({ type = "shop", name = "corner", x = 0, y = 0, z = 10, data = { stock = "electronics" } }) ~= nil end)
register_command("t_ask", function(_, w) call("xel_phone", "t_replace", tonumber(w[1]), w[2], tonumber(w[3])) end)
register_command("t_away", function(_, w) call("xel_phone", "t_far", tonumber(w[1]), w[2]) end)
`,
});
const same = (a, b, what) => { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`${what}: ${JSON.stringify(a)} instead of ${JSON.stringify(b)}`); };
const list = v => Object.values(v ?? {});
let last = 0;
const send = (p, name, ...args) => {
  const id = `t${++last}`, from = p.events.length;
  p.emit('xel:cb:xel_phone', id, name, ...args);
  return until(`an answer to ${name}`, () => p.events.slice(from).find(e => e.name === 'xel:cbr:xel_phone' && e.args[0] === id), 9000)
    .then(e => (e.args[1] !== true || e.args[2] == null ? { no: e.args[3] ?? e.args[2] } : e.args[2]));
};
const good = async (p, name, ...args) => { const r = await send(p, name, ...args); if (r && r.no !== undefined) throw new Error(`${name}: refused, ${r.no}`); return r; };
const no = async (p, reason, name, ...args) => same((await send(p, name, ...args)).no, reason, name);
const run = line => s.run(line, new RegExp(`${line.split(' ')[0]}: (.*)`)).then(m => m[1]);
const state = p => good(p, 'state');
const cards = async p => list(JSON.parse(await run(`t_cards ${p.id}`)).cards);
const inBag = async p => list(JSON.parse(await run(`t_inbag ${p.id}`)).items);
const cash = p => p.data.money.cash;
// What `times` requests at once come to.
const ask = async (p, number, times = 1) => {
  const from = s.lines.length;
  await s.run(`t_ask ${p.id} ${number} ${times}`);
  return until('the answers', () => { const l = s.lines.slice(from).map(x => x.match(/t_done: (.*)/)?.[1]).filter(Boolean); return l.length === times && l; }, 15000);
};
const row = async number => { const d = await s.disk('xel_phone'); const r = d.get(`SELECT holder, card, pending FROM xel_phone_lines WHERE number = '${number}'`); d.close(); return r; };
const edit = async sql => { const d = await s.disk('xel_phone'); d.run(sql); d.close(); };
const again = async () => { await s.run('restart xel_phone'); await sleep(1500); await until('the phone', async () => { const r = await send(ann, 'state').catch(() => ({ no: 1 })); return !r.no; }, 20000); };
const desk = async p => { await usePlace(p, 'shop'); await p.choose('^My phone lines$'); };
const give = (from, to) => from.emit('xel:target', 'xel_phone/givenumber', { kind: 'player', player: to.id, x: to.at[0], y: to.at[1], z: 10 });
const working = async number => { let n = 0; for (const p of [ann, bob, cat]) if (list((await state(p)).sims).includes(number)) n++; return n; };

const ann = await play(s, 'ann', [0, 0, 10]), bob = await play(s, 'bob', [1, 0, 10]), cat = await play(s, 'cat', [300, 0, 10]);
for (const p of [ann, bob, cat]) {
  const take = p.take.bind(p);
  p.take = e => { take(e); if (e.name === 'xel:ui:progress' && !p.slow) setTimeout(() => p.emit('xel:ui:result', e.args[0], true), e.args[1].ms + 20); };
}
let A, B, C;

await test('a number belongs to who had it first; its card says which one it is', async () => {
  await run('t_shop');
  await until('the phone', async () => { const r = await send(ann, 'state'); return !r.no; });
  const nums = [];
  for (const p of [ann, bob, cat]) { await run(`t_item ${p.id} phone`); nums.push(await until('a number', async () => (await state(p)).number)); }
  [A, B, C] = nums;
  const st = await state(ann);
  same([st.holder, st.blocked], [true, 0], 'the state');
  const r = await row(A), [card] = await cards(ann);
  same([r.holder, r.card], [ann.data.citizenid, card.card], 'the row');
  if (!/^[a-z0-9]{16}$/.test(card.card)) throw new Error('an odd card: ' + card.card);
  await good(ann, 'contacts.save', { name: 'Bobby', number: B });
  await good(ann, 'messages.send', { to: B, text: 'Before' });
  await good(ann, 'calls.start', C); await sleep(300); await good(ann, 'calls.hangup');
  await until('the call in the list', async () => list((await good(ann, 'calls.log')).calls).length === 1);
});

await test("another's card, given by hand or taken: all of it is read, nothing else, and its holder's messages stay unread", async () => {
  const before = await good(ann, 'contacts.list'), from = bob.events.length;
  await good(bob, 'messages.send', { to: A, text: 'For Ann' });
  await run(`t_take ${bob.id} simcard`);
  same(await run(`t_give ${ann.id} ${bob.id} simcard`), 'true', 'given');
  const st = await until('bob has it', async () => { const r = await state(bob); return r.number === A && r; });
  same([st.holder, st.unread.messages], [false, 1], 'his state');
  await bob.told(/in somebody else's name: you can read/, from);
  const id = list(before.people)[0].id;
  // Read, by whoever has the card.
  same(list((await good(bob, 'messages.threads')).threads).map(t => t.number), [B], 'its conversations');
  same(list((await good(bob, 'messages.read', B)).messages).map(m => m.text), ['For Ann', 'Before'], 'its messages');
  same(await good(bob, 'contacts.list'), before, 'its contacts');
  same(list((await good(bob, 'contacts.find', 'bob')).people).length, 1, 'found'); await good(bob, 'contacts.blocked');
  same(list((await good(bob, 'calls.log')).calls).length, 1, 'its calls');
  // Somebody rings and writes: he reads it, his phone doesn't ring, and the caller isn't told why.
  const b0 = bob.events.length, c0 = cat.events.length;
  await good(cat, 'calls.start', A);
  await cat.next('xel_phone:call', a => a[0].state === 'ended' && a[0].why === 'unavailable', 12000, c0);
  if (bob.events.slice(b0).some(e => e.name === 'xel_phone:call')) throw new Error('it rang');
  await good(cat, 'messages.send', { to: A, text: 'Ann?' });
  same((await bob.next('xel_phone:message', () => true, 5000, b0)).args[0].text, 'Ann?', 'he reads it');
  await until('the missed call', async () => (await state(bob)).unread.calls === 1);
  await good(bob, 'calls.log');
  // Nothing else, one by one.
  const refused = {
    'messages.send': [{ to: C, text: 'x' }], 'messages.delete': [B], 'contacts.save': [{ name: 'Cat', number: C }], 'contacts.remove': [id],
    'contacts.block': [C, true], 'contacts.near': [], 'contacts.share': [{ to: ann.id }], 'calls.start': [C], 'calls.answer': ['x', true],
  };
  const writes = [];
  for (const file of ['messages', 'contacts', 'calls', 'lines', 'photos', 'notices', 'social']) {
    const code = readFileSync(new URL(`../resources/xel_phone/server/${file}.luau`, import.meta.url), 'utf8');
    for (const m of code.matchAll(/Phone\.answer\("([\w.]+)", (\{.*?\}), function/g)) {
      const kind = m[2].match(/sim = ("?\w+"?)/)?.[1];
      if (/^(messages|contacts|calls|sim)\./.test(m[1]) && !['"read"', '"write"'].includes(kind)) throw new Error(`${m[1]}: neither read nor write`);
      if (kind === '"write"') writes.push(m[1]);
    }
  }
  same(writes.sort(), Object.keys(refused).sort(), 'every one of them is tried here');
  for (const [name, args] of Object.entries(refused)) await no(bob, 'not_yours', name, ...args);
  await no(bob, 'not_yours', 'contacts.save', { id, name: 'Renamed', number: B }); await no(bob, 'not_yours', 'contacts.block', C, false);
  await no(bob, 'not_yours', 'calls.answer', 'x', false);
  let mark = bob.events.length;
  give(bob, ann); await bob.told(/in somebody else's name/, mark);
  // Nor is anything written on it by a number somebody gives him.
  await no(cat, 'too_far', 'contacts.share', { to: bob.id });
  cat.move([2, 0, 10]); await sleep(900);
  await no(cat, 'they_cannot', 'contacts.share', { to: bob.id });
  cat.move([300, 0, 10]); await sleep(900);
  // What is his own still is.
  await good(bob, 'photos.list'); await good(bob, 'notices.list'); await good(bob, 'settings.set', { off: false });
  await good(bob, 'social.create', { handle: 'bob_1', name: 'Bob' }); await good(bob, 'social.post', { text: 'Mine' });
  same(list((await good(bob, 'messages.threads')).threads).map(t => t.unread), [1, 1], 'still unread');
  // His own card back: it goes first, wherever hers is.
  await run(`t_item ${bob.id} simcard ${JSON.stringify({ number: B, card: (await row(B)).card })}`);
  await until('his own', async () => (await state(bob)).number === B);
  await good(bob, 'messages.send', { to: C, text: 'Mine again' });
  while ((await cards(bob)).length) await run(`t_take ${bob.id} simcard`);
  for (const [p, n] of [[ann, A], [bob, B]]) await run(`t_item ${p.id} simcard ${JSON.stringify({ number: n, card: (await row(n)).card })}`);
  const hers = await until('her number', async () => { const r = await state(ann); return r.number === A && r; });
  same([hers.holder, hers.unread.messages, hers.unread.calls], [true, 2, 1], 'all as he found it');
  same(await good(ann, 'contacts.list'), before, 'the same contacts');
  await good(ann, 'calls.log'); for (const n of [B, C]) await good(ann, 'messages.read', n);
  same([(await state(ann)).unread.messages, (await state(ann)).unread.calls], [0, 0], 'she has read them');
  await until('his', async () => (await state(bob)).number === B);
});

await test("handed over by hand, the card is read by who has it, and the line isn't theirs to replace", async () => {
  same(await run(`t_give ${ann.id} ${bob.id} simcard`), 'true', 'given');
  await until('bob has it', async () => list((await state(bob)).sims).includes(A));
  await good(bob, 'sim.use', A);
  same((await state(bob)).holder, false, 'not in his name');
  same(list((await good(bob, 'contacts.list')).people).map(c => c.name), ['Bobby'], 'he reads the contacts');
  await run(`t_take ${bob.id} simcard`); // whichever goes, he asks for hers
  const before = [cash(bob), JSON.stringify(await row(A))];
  same(await ask(bob, A), ['nil not_holder'], "bob for ann's");
  same(await ask(cat, A), ['nil not_holder'], "cat for ann's");
  same(await ask(bob, '000-0000'), ['nil not_holder'], 'a number that is none');
  same([cash(bob), JSON.stringify(await row(A))], before, 'nothing changed');
  // At the counter he sees his own, and a row that isn't there is no row.
  await desk(bob);
  const ui = await until('his lines', () => bob.ui.kind === 'menu' && bob.ui.def.items.some(i => i.label === B) && bob.ui);
  same(ui.def.items.map(i => i.label), [B], 'his lines');
  bob.ui = {}; bob.emit('xel:ui:result', ui.id, 2); await sleep(500);
  if (bob.ui.kind) throw new Error('something opened: ' + bob.ui.def.title);
  // Both cards back to bob: his own and hers, with the ids they had.
  for (const [p, n] of [[bob, A], [bob, B]]) if (!(await cards(p)).some(c => c.number === n)) await run(`t_item ${p.id} simcard ${JSON.stringify({ number: n, card: (await row(n)).card })}`);
  await until('both', async () => list((await state(bob)).sims).length === 2);
});

await test('a refused payment changes nothing: no money, walked away, no room', async () => {
  const before = JSON.stringify(await row(A));
  await desk(ann); await ann.choose(`^${A}$`);
  await until('the ways', () => ann.ui.kind === 'menu' && ann.ui.def.items.some(i => /pay in cash/.test(i.label)));
  const had = cash(ann);
  await run(`t_cash ${ann.id} 49`); await until('49', () => cash(ann) === 49);
  const from = ann.events.length;
  await ann.choose('^New card, pay in cash$');
  await ann.told(/can't afford/, from);
  same([cash(ann), JSON.stringify(await row(A)), (await cards(ann)).length], [49, before, 0], 'after');
  await run(`t_cash ${ann.id} ${had}`); await until('her money', () => cash(ann) === had);
  const at = s.lines.length;
  await s.run(`t_away ${ann.id} ${A}`); await s.line(/t_done: walked_away/, 5000, at);
  same([cash(ann), JSON.stringify(await row(A)), (await cards(ann)).length], [had, before, 0], 'after walking away');
  same(list((await state(bob)).sims).includes(A), true, "bob's still works");
});

await test('replaced at the shop: same number, contacts, messages and calls; the old card is dead and says so', async () => {
  const had = cash(ann), from = bob.events.length;
  await desk(ann); await ann.choose(`^${A}$`); await ann.choose('^New card, pay in cash$');
  await until('paid', () => cash(ann) === had - 50);
  const st = await until('her number', async () => { const r = await state(ann); return r.number && r; });
  same([st.number, st.holder], [A, true], 'ann');
  same(list((await good(ann, 'contacts.list')).people).map(c => c.name), ['Bobby'], 'contacts');
  same(list((await good(ann, 'messages.read', B)).messages).map(m => m.text), ['For Ann', 'Before'], 'messages');
  same(list((await good(ann, 'calls.log')).calls).length, 2, 'calls');
  await bob.told(/This SIM card is blocked/, from);
  const his = await state(bob);
  same([list(his.sims), his.number, his.blocked], [[B], B, 1], 'bob');
  await no(bob, 'not_found', 'sim.use', A);
  const dead = (await cards(bob)).filter(c => c.blocked);
  same([dead.length, dead[0].number, dead[0].label], [1, undefined, 'Blocked SIM card'], 'the old card has no number left');
  const mark = bob.events.length, hers = ann.events.length;
  await good(cat, 'messages.send', { to: A, text: 'Who has it?' });
  await ann.next('xel_phone:message', a => a[0].text === 'Who has it?', 5000, hers);
  if (bob.events.slice(mark).some(e => e.name === 'xel_phone:message')) throw new Error('bob read it');
});

await test('a blocked card alone: nothing but its own reason, also once given to another', async () => {
  while ((await cards(bob)).length) await run(`t_take ${bob.id} simcard`);
  await run(`t_item ${bob.id} simcard {"number":"${A}","card":"aaaaaaaaaaaaaaaa"}`);
  await until('blocked', async () => (await state(bob)).blocked === 1);
  await no(bob, 'sim_blocked', 'messages.threads'); await no(bob, 'sim_blocked', 'calls.start', C); await no(bob, 'sim_blocked', 'contacts.list');
  const from = bob.events.length;
  await useItem(bob, 'simcard'); await bob.told(/This SIM card is blocked/, from);
  same((await state(bob)).number, undefined, 'still none');
  await run(`t_give ${bob.id} ${cat.id} simcard`);
  await until('cat has it', async () => (await state(cat)).blocked === 1);
  same((await state(cat)).number, C, 'and keeps her own');
  await until('gone', async () => (await cards(bob)).length === 0);
  // Without an id, as before lines had a holder: not a way round it either.
  await run(`t_item ${bob.id} simcard {"number":"${A}"}`);
  await until('blocked', async () => (await state(bob)).blocked === 1);
  await run(`t_take ${bob.id} simcard`);
});

await test('phone and card in the bag they carry: they work as in the pockets, and nothing is asked', async () => {
  while ((await cards(bob)).length) await run(`t_take ${bob.id} simcard`);
  await run(`t_item ${bob.id} duffelbag`);
  await until('none', async () => !(await state(bob)).number);
  // A card without a number yet: it gets one there. Something else has the same place in the pockets, and is left alone.
  const pockets = await run(`t_pockets ${bob.id}`), from = bob.events.length;
  await run(`t_stow ${bob.id} simcard`);
  const st = await until('a number', async () => { const r = await state(bob); return r.number && r; });
  same([st.holder, (await inBag(bob)).map(i => [i.name, i.number])], [true, [['simcard', st.number]]], 'the card in the bag');
  same(await run(`t_pockets ${bob.id}`), pockets, 'the pockets');
  await good(bob, 'messages.send', { to: C, text: 'Out of the bag' }); await good(bob, 'calls.start', C); await good(bob, 'calls.hangup');
  // The phone too, and then neither.
  await run(`t_take ${bob.id} phone`); await until('no phone', async () => !(await state(bob)).phone);
  await run(`t_stow ${bob.id} phone`);
  const both = await until('the phone', async () => { const r = await state(bob); return r.phone && r; });
  same([both.item, both.number], ['phone', st.number], 'both in the bag');
  if (bob.notices(from).some(t => /bag/i.test(t))) throw new Error('said: ' + bob.notices(from));
  // A dead card there is blocked like any other, and only that one.
  await run(`t_bagged ${bob.id} {"number":"${A}","card":"aaaaaaaaaaaaaaaa"}`);
  await until('blocked', async () => (await state(bob)).blocked === 1);
  same((await inBag(bob)).filter(i => i.name === 'simcard').map(i => [i.number ?? null, !!i.blocked]), [[st.number, false], [null, true]], 'the cards in the bag');
  // The bag goes: so does what is in it.
  await run(`t_give ${bob.id} ${cat.id} duffelbag`);
  await until('nothing left', async () => { const r = await state(bob); return !r.phone && !r.number; });
  await until("cat has his card", async () => list((await state(cat)).sims).includes(st.number));
  await run(`t_take ${cat.id} duffelbag`); await run(`t_item ${bob.id} phone`);
});

await test('with the working card on them nobody pays; eight requests at once: one card, paid once', async () => {
  const had = cash(ann);
  same(await ask(ann, A), ['nil have_card'], 'she has it');
  await run(`t_take ${ann.id} simcard`); await until('none', async () => !(await state(ann)).number);
  const r = await ask(ann, A, 8);
  same(r.filter(x => x.startsWith('true')).length, 1, 'answers ' + r);
  await until('paid', () => cash(ann) === had - 50); await sleep(500);
  same([cash(ann), (await cards(ann)).length, await working(A)], [had - 50, 1, 1], 'money, cards, working');
  // One after the other: the second finds the card of the first.
  same(await ask(ann, A), ['nil have_card'], 'again');
});

await test('stopped half way: before the payment the old card works, after it the new one does, never both', async () => {
  const [card] = await cards(ann);
  await edit(`UPDATE xel_phone_lines SET pending = 'bbbbbbbbbbbbbbbb' WHERE number = '${A}'`);
  await again();
  same([(await state(ann)).number, await working(A)], [A, 1], 'before the payment');
  await run(`t_give ${ann.id} ${cat.id} simcard`); await until('cat has it', async () => list((await state(cat)).sims).includes(A));
  // Paid, and the server stopped before the line knew.
  await run(`t_item ${ann.id} simcard {"number":"${A}","card":"bbbbbbbbbbbbbbbb"}`);
  await until('the new one', async () => (await state(ann)).number === A);
  await until("cat's is blocked", async () => !list((await state(cat)).sims).includes(A));
  same(await working(A), 1, 'one works');
  const r = await row(A);
  same([r.card, r.pending ?? null], ['bbbbbbbbbbbbbbbb', null], 'the row');
  await run(`t_item ${bob.id} simcard {"number":"${A}","card":"${card.card}"}`);
  await until('the old one, found again', async () => (await state(bob)).blocked === 1);
  await run(`t_take ${bob.id} simcard`);
  await again();
  same([(await state(ann)).number, await working(A)], [A, 1], 'after a restart');
});

await test('a card from before this: it works, and is its first carrier\'s', async () => {
  await run(`t_item ${bob.id} simcard {"number":"599-0001"}`);
  await until('his', async () => (await state(bob)).number === '599-0001');
  same([(await state(bob)).holder, (await row('599-0001')).card], [true, ''], 'the row');
  await run(`t_take ${bob.id} simcard`);
  same(await ask(bob, '599-0001'), ['true nil'], 'replaced');
  await run(`t_item ${cat.id} simcard {"number":"599-0001"}`);
  await sleep(400); same(await working('599-0001'), 1, 'one works');
  await run(`t_take ${bob.id} simcard`);
});

await test('its card is in the bag: she has it, so nothing is sold; with full pockets a new one goes there, or nothing is paid', async () => {
  await run(`t_take ${ann.id} simcard`); await run(`t_item ${ann.id} duffelbag`);
  const card = JSON.stringify({ number: A, card: (await row(A)).card });
  await run(`t_bagged ${ann.id} ${card}`);
  await until('her number', async () => (await state(ann)).number === A);
  let before = [cash(ann), JSON.stringify(await row(A))];
  ann.ui = {}; await desk(ann);
  const ui = await until('her lines', () => ann.ui.kind === 'menu' && ann.ui.def.items.some(i => i.label === A) && ann.ui);
  same(ui.def.items.find(i => i.label === A).right, 'On you', 'where it is');
  let from = ann.events.length;
  await ann.choose(`^${A}$`); await ann.choose('^New card, pay in cash$'); await ann.told(/You have this line's card on you/, from);
  same([cash(ann), JSON.stringify(await row(A)), (await cards(ann)).length], [...before, 0], 'nothing paid');
  // Lost, bag and all; and her pockets full.
  await run(`t_take ${ann.id} duffelbag`); await until('none', async () => !(await state(ann)).number);
  const filled = [];
  for (const name of ['water', 'bread', 'rope', 'lockpick', 'radio', 'bandage', 'cola']) if (await run(`t_item ${ann.id} ${name}`) === 'true') filled.push(name);
  same(await run(`t_item ${ann.id} burger`), 'nil', 'room for more');
  from = ann.events.length;
  await desk(ann); await ann.choose(`^${A}$`); await ann.choose('^New card, pay in cash$'); await ann.told(/room|pockets|full/i, from);
  same([cash(ann), JSON.stringify(await row(A)), (await cards(ann)).length], [...before, 0], 'full pockets, no bag');
  // A phone at the counter, the same way.
  from = ann.events.length;
  await usePlace(ann, 'shop'); await ann.choose('^Phone$'); await ann.choose('^Pay in cash$'); await ann.told(/pockets/i, from);
  same(cash(ann), before[0], 'no phone, no money gone'); ann.ui = {};
  await run(`t_item ${ann.id} duffelbag`);
  same(await ask(ann, A, 4).then(r => r.filter(x => x.startsWith('true')).length), 1, 'four requests, one card');
  await until('paid once', () => cash(ann) === before[0] - 50);
  await until('her number', async () => (await state(ann)).number === A);
  same([(await cards(ann)).length, (await inBag(ann)).map(i => i.number), await working(A)], [0, [A], 1], 'the card is in the bag');
  for (const name of filled) await run(`t_take ${ann.id} ${name}`);
  await good(ann, 'messages.send', { to: C, text: 'From the bag' }); // and it is hers to write with
  // Her number is given from there too, to somebody who has a card of their own to write it on.
  while ((await cards(bob)).length) await run(`t_take ${bob.id} simcard`);
  await run(`t_item ${bob.id} simcard ${JSON.stringify({ number: B, card: (await row(B)).card })}`);
  await until('his number', async () => (await state(bob)).number === B);
  from = ann.events.length; bob.ui = {}; const his = bob.events.length;
  give(ann, bob); await bob.fill({});
  await bob.told(/is in your contacts/, his); await ann.told(/kept the number/, from);
});

await test('giving one\'s number with a blocked card, or none: the right words', async () => {
  while ((await cards(bob)).length) await run(`t_take ${bob.id} simcard`);
  let from = bob.events.length;
  give(bob, ann); await bob.told(/You don't have a SIM card/, from);
  await run(`t_item ${bob.id} simcard {"number":"${A}","card":"aaaaaaaaaaaaaaaa"}`);
  await until('blocked', async () => (await state(bob)).blocked === 1);
  await sleep(1000); from = bob.events.length;
  give(bob, ann); await bob.told(/Your SIM card is blocked/, from);
  await run(`t_take ${bob.id} simcard`);
});

const handOver = async () => { await desk(ann); await ann.choose(`^${A}$`); await ann.choose('^Hand the line over$'); await ann.choose('^Bob Dale$'); };
await test('a line handed over: only if both say yes, with its card, and it can be replaced by its new holder alone', async () => {
  await handOver();
  let ui = await until('her question', () => ann.ui.kind === 'dialog' && ann.ui);
  ann.ui = {}; ann.emit('xel:ui:result', ui.id, false); await sleep(400);
  if (bob.ui.kind === 'dialog') throw new Error('bob is asked though she said no');
  await handOver(); await ann.fill({});
  ui = await until('his question', () => bob.ui.kind === 'dialog' && bob.ui);
  let from = ann.events.length;
  bob.ui = {}; bob.emit('xel:ui:result', ui.id, false);
  await ann.told(/They said no/, from);
  same([(await row(A)).holder, (await state(ann)).number], [ann.data.citizenid, A], 'still hers');
  from = ann.events.length; await handOver(); await ann.told(/They said no/, from); // not asked again so soon
  if (bob.ui.kind === 'dialog') throw new Error('bob is asked again at once');
  await sleep(2100);
  // He says yes from far away.
  await handOver(); await ann.fill({});
  await until('his question', () => bob.ui.kind === 'dialog');
  bob.move([60, 0, 10]); await sleep(900); from = ann.events.length;
  await bob.fill({}); await ann.told(/Nobody is close enough/, from);
  same((await row(A)).holder, ann.data.citizenid, 'still hers'); bob.move([1, 0, 10]); await sleep(900);
  // Her card is in her bag: it goes to him all the same.
  same((await inBag(ann)).map(i => i.number), [A], 'where her card is');
  await handOver(); await ann.fill({}); await bob.fill({});
  await until('his', async () => (await state(bob)).number === A);
  same([(await row(A)).holder, (await state(bob)).holder, [...await cards(ann), ...await inBag(ann)].filter(c => c.number === A).length], [bob.data.citizenid, true, 0], 'the line and the card');
  same(await ask(ann, A), ['nil not_holder'], 'she has no say in it any more');
  // Everything on it is his now.
  await good(bob, 'messages.send', { to: C, text: 'New owner' });
  const kept = list((await good(bob, 'contacts.list')).people)[0];
  await good(bob, 'contacts.save', { id: kept.id, name: 'Renamed', number: kept.number }); await good(bob, 'contacts.block', C, true); await good(bob, 'contacts.block', C, false);
  await good(bob, 'calls.start', C); await good(bob, 'calls.hangup');
  await good(bob, 'messages.delete', C); await good(bob, 'contacts.remove', kept.id);
  await run(`t_take ${bob.id} simcard`);
  same(await ask(bob, A), ['true nil'], 'he has');
  same(await working(A), 1, 'one works');
});

const pick = (thief, victim) => thief.emit('xel:target', 'xel_phone/steal', { kind: 'player', player: victim.id, x: victim.at[0], y: victim.at[1], z: 10 });
const bars = (p, from) => p.events.slice(from).filter(e => e.name === 'xel:ui:progress').length;
await test('taking a phone or a card: only from who can\'t stop it, close by, and nothing else is shown', async () => {
  await run(`t_item ${bob.id} water`); await run(`t_item ${bob.id} phone_blue {"tint":6,"label":"Large Phone, black"}`); await run(`t_item ${bob.id} phone_blue {"tint":21,"label":"Large Phone, lilac"}`);
  same(await run(`t_exact ${bob.id} ${ann.id}`), Array(4).fill('not_enough_items').join(' '), 'not the thing asked for');
  same([await run(`t_blue ${bob.id}`), await run(`t_blue ${ann.id}`)], ['6 21', ''], 'both his');
  ann.move([2, 0, 10]); await sleep(900);
  let from = ann.events.length;
  pick(ann, bob); await ann.told(/unable to stop you/, from);
  await run(`t_cuff ${bob.id} true`); await sleep(300);
  cat.move([30, 0, 10]); await sleep(900); const c0 = cat.events.length;
  pick(cat, bob); await sleep(700); same(bars(cat, c0), 0, 'a bar from afar'); cat.move([300, 0, 10]);
  // Free again while it lasts.
  from = ann.events.length; ann.slow = true;
  pick(ann, bob); await until('the bar', () => bars(ann, from) === 1);
  await run(`t_cuff ${bob.id} false`); await ann.told(/You let go/, from); ann.slow = false;
  await run(`t_cuff ${bob.id} true`); await sleep(1100);
  from = ann.events.length; const his = bob.events.length;
  pick(ann, bob);
  const ui = await until('what he has', () => ann.ui.kind === 'menu' && ann.ui.def.title === 'What to take' && ann.ui);
  same(ui.def.items.map(i => i.label).sort(), ['Large Phone, black', 'Large Phone, lilac', 'Phone', `SIM card ${A}`], 'phones and cards alone');
  await bob.told(/going for your phone/, his);
  await ann.choose('lilac'); await ann.told(/You took: Large Phone, lilac/, from); await bob.told(/took this from you/, his);
  same([await run(`t_blue ${bob.id}`), await run(`t_blue ${ann.id}`)], ['6', '21'], 'that very one');
  same([bob.data.items.phone, bob.data.items.water], [1, 1], 'the rest is his');
  await run(`t_take ${bob.id} phone_blue`);
  // Again at once: too soon.
  from = ann.events.length; pick(ann, bob); await sleep(400); same(bars(ann, from), 0, 'a bar too soon');
});

await test('a stolen card works until its holder has it replaced', async () => {
  await sleep(1100);
  pick(ann, bob); await ann.choose('^SIM card');
  await until('ann has it', async () => list((await state(ann)).sims).includes(A));
  await run(`t_cuff ${bob.id} false`);
  same(await ask(ann, A), ['nil not_holder'], 'the thief can\'t make it hers');
  same(await ask(bob, A), ['true nil'], 'its holder');
  await until('blocked', async () => (await state(ann)).blocked >= 1);
  same([await working(A), (await state(bob)).number], [1, A], 'one works, his');
});

await test('taken out of their bag as out of their pockets; without room it stays with them', async () => {
  await sleep(1100);
  for (const p of [ann, bob]) if (p.data.items.duffelbag) await run(`t_take ${p.id} duffelbag`);
  await run(`t_item ${bob.id} duffelbag`);
  await run(`t_bagged ${bob.id} {"tint":3,"label":"Large Phone, green"} phone_blue`); await run(`t_cuff ${bob.id} true`);
  while (await run(`t_take ${bob.id} phone`) === 'true'); while ((await cards(bob)).length) await run(`t_take ${bob.id} simcard`);
  same((await inBag(bob)).map(i => i.label), ['Large Phone, green'], 'in his bag');
  for (const name of ['water', 'bread', 'rope', 'lockpick', 'radio', 'bandage', 'cola']) await run(`t_item ${ann.id} ${name}`);
  let from = ann.events.length;
  pick(ann, bob); await ann.told(/room|pockets|full/i, from);
  same([(await inBag(bob)).length, (await inBag(ann)).length], [1, 0], 'still his');
  await run(`t_item ${ann.id} duffelbag`); await sleep(1600); from = ann.events.length;
  pick(ann, bob); await ann.told(/You took: Large Phone, green/, from);
  same([await inBag(bob), (await inBag(ann)).map(i => [i.name, i.tint])], [[], [['phone_blue', 3]]], 'in her bag now');
  await run(`t_cuff ${bob.id} false`); await run(`t_take ${ann.id} duffelbag`); await run(`t_take ${bob.id} duffelbag`);
  for (const name of ['rope', 'lockpick', 'radio', 'bandage', 'cola']) await run(`t_take ${ann.id} ${name}`);
  await run(`t_item ${bob.id} phone`); await run(`t_item ${bob.id} simcard ${JSON.stringify({ number: A, card: (await row(A)).card })}`);
  await until('his again', async () => (await state(bob)).number === A);
});

await test('hands up is enough; the setting off: nothing happens at all', async () => {
  await sleep(1100);
  bob.say('/e handsup'); await sleep(500);
  let from = ann.events.length;
  pick(ann, bob); await until('the bar', () => bars(ann, from) === 1); await ann.shut();
  const file = `${s.dir}/resources/xel_phone/server_config.luau`, was = readFileSync(file, 'utf8');
  writeFileSync(file, was + '\nConfig.theft.enabled = false\n'); await again();
  const before = JSON.stringify(bob.data.items); from = ann.events.length;
  pick(ann, bob); await sleep(1200);
  same([bars(ann, from), JSON.stringify(bob.data.items)], [0, before], 'off');
  // Phones alone: the card isn't shown.
  writeFileSync(file, was + '\nConfig.theft.sims = false\n'); await again();
  pick(ann, bob); await ann.told(/You took: Phone/, from);
  same(list((await state(bob)).sims).includes(A), true, 'his card');
});

await test('however the phone leaves them, their game is told without asking, and nothing answers any more', async () => {
  await sleep(1100);
  for (const p of [ann, bob]) { if (p.data.items.duffelbag) await run(`t_take ${p.id} duffelbag`); while (await run(`t_take ${p.id} phone`) === 'true'); while (await run(`t_take ${p.id} phone_blue`) === 'true'); }
  const got = async () => { const from = bob.events.length; await run(`t_item ${bob.id} phone`); await told(true, from); return bob.events.length; };
  const told = (has, from) => until(`a phone: ${has}`, () => bob.events.slice(from).findLast(e => e.name === 'xel_phone:state')?.args[0].phone === has);
  const slot = async () => JSON.parse(await run(`t_pockets ${bob.id}`)).find(i => i[1] === 'phone')[0];
  const gone = async from => { await told(false, from); for (const name of ['messages.threads', 'contacts.list', 'photos.list', 'settings.set', 'calls.start']) await no(bob, 'no_phone', name, {}); };
  await until('nothing', async () => !(await state(bob)).phone);
  bob.move([60, 0, 10]); await sleep(800); // away from the shop: nothing is dropped there
  let from = await got(); await sleep(600); bob.emit('xel:inv:drop', await slot(), 1); await gone(from); // on the ground
  bob.move([1, 0, 10]);
  from = await got(); await sleep(1100); await run(`t_give ${bob.id} ${ann.id} phone`); await gone(from); // given
  from = await got(); await sleep(600); await run(`t_stash ${bob.id}`); await until('the boot', () => bob.inventory?.other); // in a trunk
  bob.emit('xel:inv:move', 'player', await slot(), 'other', 1, 1); await gone(from); bob.emit('xel:inv:close');
  from = await got(); await run(`t_take ${bob.id} phone`); await run(`t_item ${bob.id} duffelbag`); await run(`t_stow ${bob.id} phone`); await sleep(500); // in their bag it works
  same((await state(bob)).phone, true, 'in the bag they carry'); from = bob.events.length; await run(`t_give ${bob.id} ${cat.id} duffelbag`).catch(() => {}); await run(`t_take ${bob.id} duffelbag`).catch(() => {});
  if (!bob.data.items.duffelbag) await gone(from); else throw new Error('still has the bag');
  await again(); same((await state(bob)).phone, false, 'after a restart'); await no(bob, 'no_phone', 'messages.threads');
});

await test('no error in the log', async () => same(s.errors().filter(l => !/player .*left/.test(l)), [], 'errors'));
await s.remove();
finish();
