/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_phone's server side: numbers on SIM cards, contacts, messages, calls, notices, photos and the players' network, with
// games that lie, hurry or send rubbish. `node tests/phone.test.mjs [part of a name]`
import { existsSync, readFileSync } from 'node:fs';
import { crc32, deflateSync } from 'node:zlib';
import { randomBytes } from 'node:crypto';
import { test, finish, until, sleep } from './harness.mjs';
import { boot, play, useItem, usePlace } from './cars.mjs';

const s = await boot({
  ours: ['xel_core', 'xel_phone', 'xel_shops'],
  config: 'Config.start.items = {}\nConfig.death.seconds = 1\nregister_command("t_lose", function(_, w) Config.death.loseItems = w[1] == "true" print("t_lose: ok") end)',
  files: {
    'xel_phone/server_config.luau': t => t + `
Config.contacts.pause = 1
Config.messages.rate, Config.messages.length, Config.messages.page = { 6, 3 }, 40, 5
Config.messages.history = 12
Config.calls.ring, Config.calls.rate = 2, { 50, 60 }
Config.photos.perPlayer, Config.photos.rate = 4, { 12, 4 }
Config.social.postRate, Config.social.commentRate, Config.social.posts, Config.social.page = { 5, 3 }, { 4, 3 }, 6, 3
Config.social.comments, Config.social.hideAfter = 5, 2
Config.notices.max = 5
Config.reads = { 5000, 10 }
`,
  },
  probe: `
go("t_item", function(w) return XEL.getPlayer(tonumber(w[1])):addItem(w[2], 1) end)
go("t_tint", function(w) return XEL.getPlayer(tonumber(w[1])):addItem(w[2], 1, json.decode(table.concat(w, " ", 3))) end)
go("t_shared", function(w) return tostring(player_data.get(tonumber(w[1]), "xel_phone:model")) .. " " .. tostring(player_data.get(tonumber(w[1]), "xel_phone:tint")) end)
go("t_shop", function() local ok, why = XEL.addPlace({ type = "shop", name = "corner", x = 500, y = 0, z = 10, data = { stock = "general" } }) return tostring(ok ~= nil) .. " " .. tostring(why) end)
go("t_give", function(w) return XEL.getPlayer(tonumber(w[1])):giveItem(XEL.getPlayer(tonumber(w[2])), w[3], 1) end)
go("t_take", function(w) return XEL.getPlayer(tonumber(w[1])):removeItem(w[2], 1) end)
go("t_up", function(w) return XEL.getPlayer(tonumber(w[1])):revive() end)
go("t_cuff", function(w) return XEL.getPlayer(tonumber(w[1])):setMeta("cuffed", w[2] == "true") end)
go("t_notify", function(w)
	local ok, why = call("xel_phone", "notify", tonumber(w[1]) or w[1], { title = w[2], text = w[3], app = "garage", action = { plate = "ABC" } })
	return tostring(ok) .. " " .. tostring(why)
end)
go("t_badnotice", function(w)
	local out = {}
	for _, n in { false, {}, { title = ("x"):rep(500) }, { title = "ok", app = "no spaces" }, { title = "ok", action = ("y"):rep(900) } } do
		table.insert(out, tostring((call("xel_phone", "notify", tonumber(w[1]), n))))
	end
	return table.concat(out, " ")
end)
go("t_many", function(w) local n = 0 for i = 1, 150 do if call("xel_phone", "notify", tonumber(w[1]), { title = "Line " .. i }) then n += 1 end end return n end)
on("xel_phone:action", function(source, app, action) print("t_action: " .. source .. " " .. app .. " " .. action.plate) end)
on("voice:join", function(id, channel, how) print("t_voice: join " .. id .. " " .. channel .. " " .. how) end)
on("voice:leave", function(id, channel) print("t_voice: leave " .. id .. " " .. channel) end)
`,
});
const same = (a, b, what) => { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`${what}: ${JSON.stringify(a)} instead of ${JSON.stringify(b)}`); };
const list = v => Object.values(v ?? {}); // an empty table has no shape

// What a game asks: the answer, or {no: reason}.
let last = 0;
const send = (p, name, ...args) => {
  const id = `t${++last}`, from = p.events.length;
  p.emit('xel:cb:xel_phone', id, name, ...args);
  return until(`an answer to ${name}`, () => p.events.slice(from).find(e => e.name === 'xel:cbr:xel_phone' && e.args[0] === id), 9000)
    .then(e => (e.args[1] !== true || e.args[2] == null ? { no: e.args[3] ?? e.args[2] } : e.args[2]));
};
const good = async (p, name, ...args) => { const r = await send(p, name, ...args); if (r && r.no !== undefined) throw new Error(`${name}: refused, ${r.no}`); return r; };
const no = async (p, reason, name, ...args) => same((await send(p, name, ...args)).no, reason, `${name} ${JSON.stringify(args).slice(0, 80)}`);
const pushed = (p, name, from, check) => p.next('xel_phone:' + name, check, 5000, from).then(e => e.args[0]);
const run = (line, key = line.split(' ')[0]) => s.run(line, new RegExp(`${key}: (.*)`)).then(m => m[1]);
const state = p => good(p, 'state');
const pockets = async p => { p.inventory = null; p.emit('xel:inv:open'); await until('the pockets', () => p.inventory); p.emit('xel:inv:close'); return list(p.inventory.player.items); };
const equip = async p => {
  await run(`t_item ${p.id} phone`);
  return until(`${p.name}'s number`, async () => { const st = await state(p); return st.number; });
};
const gap = () => sleep(3100); // past the rates above

// A PNG of w by h; `noise`: one that doesn't get smaller, like a real photo.
const chunk = (name, data) => {
  const body = Buffer.concat([Buffer.from(name), data]), out = Buffer.alloc(body.length + 8);
  out.writeUInt32BE(data.length); body.copy(out, 4); out.writeUInt32BE(crc32(body), body.length + 4);
  return out;
};
const png = (w, h, { noise = false, extra = [] } = {}) => {
  const head = Buffer.alloc(13); head.writeUInt32BE(w); head.writeUInt32BE(h, 4); head[8] = 8; head[9] = 6;
  const row = w * 4 + 1, raw = noise ? randomBytes(row * h) : Buffer.alloc(row * h, 90);
  for (let y = 0; y < h; y++) raw[y * row] = 0;
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), ...extra, chunk('IDAT', deflateSync(raw, { level: 1 })), chunk('IEND', Buffer.alloc(0))]);
};
const upload = async (p, data) => {
  const text = typeof data === 'string' ? data : data.toString('base64');
  const up = await send(p, 'photos.start', text.length);
  if (up.no) return up;
  let r;
  for (let i = 1; i <= up.parts; i++) { r = await send(p, 'photos.put', up.ticket, i, text.slice((i - 1) * up.part, i * up.part)); if (r.no) return r; }
  return r;
};
const download = async (p, id) => {
  let text = '';
  for (let i = 1, parts = 1; i <= parts; i++) { const r = await send(p, 'photos.get', id, i); if (r.no) return r; parts = r.parts; text += r.data; }
  return text;
};

const ann = await play(s, 'ann', [0, 0, 10]), bob = await play(s, 'bob', [2, 0, 10]), cat = await play(s, 'cat', [500, 0, 10]);
let A, B, C;

await test('its sounds are files of the page: nobody is asked to download anything as they join', () => {
  const of = (name) => readFileSync(new URL(`../resources/${name}/resource.toml`, import.meta.url), 'utf8');
  for (const one of ['ring', 'tone']) {
    if (!existsSync(new URL(`../resources/xel_core/ui/sounds/${one}.ogg`, import.meta.url))) throw new Error(`no ${one}.ogg`);
    if (!of('xel_core').includes(`"ui/sounds/${one}.ogg"`)) throw new Error(`${one}.ogg is not sent`);
  }
  if (/^stream\s*=\s*true/m.test(of('xel_phone'))) throw new Error('stream = true asks every player');
});

await test('no phone: nothing answers but the state, and nobody has a card yet', async () => {
  const st = await until('the phone to be ready', async () => { const r = await send(ann, 'state'); return !r.no && r; });
  same([st.phone, st.number, list(st.sims).length], [false, undefined, 0], 'the state');
  for (const name of ['contacts.list', 'messages.threads', 'photos.list', 'social.feed', 'notices.list']) await no(ann, 'no_phone', name);
});

await test('a phone brings a first SIM card, once, with a number of its own', async () => {
  A = await equip(ann); B = await equip(bob); C = await equip(cat);
  for (const n of [A, B, C]) if (!/^5\d\d-\d{4}$/.test(n)) throw new Error('an odd number: ' + n);
  if (new Set([A, B, C]).size !== 3) throw new Error('the same number twice');
  same((await pockets(ann)).filter(i => i.name === 'simcard').map(i => i.label), [`SIM card ${A}`], "the card's name");
  await run(`t_take ${cat.id} simcard`);
  await until('no number', async () => !(await state(cat)).number);
  await no(cat, 'no_sim', 'messages.threads'); await no(cat, 'no_sim', 'contacts.list');
  same(list((await good(cat, 'photos.list')).photos), [], 'photos without a card');
  await sleep(500);
  if ((await pockets(cat)).some(i => i.name === 'simcard')) throw new Error('a second free card');
  await run(`t_item ${cat.id} simcard`);
  const other = await until('a new number', async () => (await state(cat)).number);
  if (other === C) throw new Error('the same number came back');
  C = other;
});

await test('the look goes with the item, and one chooses among several phones and cards', async () => {
  const st = await state(ann);
  same([st.item, st.look, st.model, st.tint], ['phone', 'classic', '63dcbe3a4dd2be9c', 6], 'the plain phone');
  await run(`t_item ${ann.id} phone_blue`);
  same((await state(ann)).item, 'phone', 'still the first');
  const from = ann.events.length;
  await useItem(ann, 'phone_blue');
  const now = await pushed(ann, 'state', from, a => a[0].item === 'phone_blue');
  same([now.look, now.model, now.tint], ['large', '27ff07a669b198f4', 0], 'the large one');
  await run(`t_item ${ann.id} simcard`);
  const sims = await until('two cards', async () => { const l = list((await state(ann)).sims); return l.length === 2 && l; });
  same((await state(ann)).number, A, 'the first is still in use');
  const second = sims.find(n => n !== A);
  same((await good(ann, 'sim.use', second)).number, second, 'the other');
  await no(ann, 'not_found', 'sim.use', B);
  await good(ann, 'sim.use', A);
});

await test('settings are kept: off, wallpaper; and only those', async () => {
  same((await good(ann, 'settings.set', { wallpaper: 'beach_01' })).wallpaper, 'beach_01', 'the wallpaper');
  for (const bad of [{ wallpaper: 'x'.repeat(90) }, { wallpaper: '<b>' }, { wallpaper: 3 }, { off: 'yes' }, 'text']) await no(ann, 'invalid', 'settings.set', bad);
  same((await state(ann)).wallpaper, 'beach_01', 'unchanged');
});

let contact;
await test('contacts: added, changed, removed, and refused', async () => {
  contact = await good(ann, 'contacts.save', { name: '  Bobby\n', number: B.replace('-', ' ') });
  same([contact.name, contact.number], ['Bobby', B], 'the contact');
  await no(ann, 'exists', 'contacts.save', { name: 'Again', number: B });
  await no(ann, 'yourself', 'contacts.save', { name: 'Me', number: A });
  await no(ann, 'unknown_number', 'contacts.save', { name: 'Ghost', number: '000-0000' });
  await no(ann, 'too_long', 'contacts.save', { name: 'x'.repeat(31), number: C });
  await no(ann, 'empty', 'contacts.save', { name: ' \u200b ', number: C });
  await no(ann, 'invalid', 'contacts.save', { name: { a: 1 }, number: C });
  await no(ann, 'not_found', 'contacts.save', { name: 'Cat', number: C, photo: 'aaaaaaaaaaaaaaaa' });
  // The same one twice at once.
  const many = await Promise.all([A, C, B].map(number => send(ann, 'contacts.save', { name: 'x', number })));
  same(many.map(r => r.no ?? 'ok'), ['yourself', 'ok', 'exists'], 'at once');
  await good(ann, 'contacts.remove', many[1].id);
  // Somebody else's contact, by its name.
  await no(bob, 'not_found', 'contacts.save', { id: contact.id, name: 'Mine now', number: C });
  await good(bob, 'contacts.remove', contact.id);
  same(list((await good(ann, 'contacts.list')).people).length, 1, 'still there');
  same((await good(ann, 'contacts.save', { id: contact.id, name: 'Bob', number: B })).name, 'Bob', 'renamed');
});

await test("a number nobody has is like any other: found, written to, rung, kept, and nothing tells it from one that doesn't answer", async () => {
  const free = '599-0000';
  const found = await good(cat, 'contacts.find', ' 5990000 '), taken = await good(cat, 'contacts.find', A);
  same([found.exact, list(found.people).length, taken.exact, list(taken.people).length], [free, 0, A, 0], 'found alike');
  for (const short of ['599-000', '599-00000', '699-0000']) same((await good(cat, 'contacts.find', short)).exact ?? null, null, short);
  await gap();
  const said = [await send(cat, 'messages.send', { to: free, text: 'x' }), await send(cat, 'messages.send', { to: '599-0001', text: 'x' })];
  same(said.map(r => r.no ?? 'sent'), ['sent', 'sent'], 'written to');
  const saved = await good(cat, 'contacts.save', { name: 'Who', number: free });
  const person = await good(cat, 'contacts.person', free);
  same([person.id, person.name, person.number, person.blocked], [saved.id, 'Who', free, false], 'what the card says');
  const from = cat.events.length;
  await good(cat, 'calls.start', free);
  await cat.next('xel_phone:call', a => a[0].state === 'ended' && a[0].why === 'unavailable', 12000, from);
  await no(cat, 'unknown_number', 'contacts.person', '12');
  if (!(await state(cat)).words.unknown_number.includes('512-3456')) throw new Error('no example in the words');
  await good(cat, 'contacts.remove', saved.id);
  for (const number of [free, '599-0001']) await good(cat, 'messages.delete', number);
});

await test('a number given to somebody near: they accept, refuse, or are too far', async () => {
  same(list(await good(ann, 'contacts.near')).map(p => p.source), [bob.id], 'who is near');
  await no(ann, 'too_far', 'contacts.share', { to: cat.id });
  bob.ui = {};
  let from = ann.events.length;
  same(await good(ann, 'contacts.share', { to: bob.id }), true, 'asked');
  await no(ann, 'busy', 'contacts.share', { to: bob.id });
  const ui = await until('the question', () => bob.ui.kind === 'dialog' && bob.ui);
  if (!ui.def.text.includes(A)) throw new Error('the question has no number: ' + ui.def.text);
  bob.ui = {}; bob.emit('xel:ui:result', ui.id, false);
  same((await pushed(ann, 'shared', from)).kept, false, 'refused');
  await no(ann, 'refused', 'contacts.share', { to: bob.id });
  await sleep(1100);
  from = ann.events.length;
  await good(ann, 'contacts.share', { to: bob.id });
  await bob.fill({});
  same((await pushed(ann, 'shared', from)).kept, true, 'kept');
  same(list((await good(bob, 'contacts.list')).people).map(c => [c.name, c.number]), [['Ann Dale', A]], "bob's contacts");
});

await test('a message: there at once, unread, read; on both sides', async () => {
  const from = bob.events.length;
  const sent = await good(ann, 'messages.send', { to: B, text: 'Hello <b>you</b>' });
  const m = await pushed(bob, 'message', from);
  same([m.number, m.name, m.text, m.at], [A, 'Ann Dale', 'Hello <b>you</b>', sent.at], 'what came');
  await bob.told(/Message from Ann Dale: Hello/, from);
  await until('one unread', async () => (await state(bob)).unread.messages === 1);
  same(list((await good(bob, 'messages.threads')).threads).map(t => [t.number, t.name, t.unread, t.mine]), [[A, 'Ann Dale', 1, false]], "bob's list");
  same(list((await good(bob, 'messages.read', A)).messages).map(x => [x.mine, x.text]), [[false, 'Hello <b>you</b>']], 'read');
  same((await state(bob)).unread.messages, 0, 'none left');
  same(list((await good(ann, 'messages.read', B)).messages).map(x => x.mine), [true], "ann's side");
});

await test('messages that are refused: empty, too long, too fast, to nobody, with a photo that is not theirs', async () => {
  await no(ann, 'empty', 'messages.send', { to: B, text: '   ' });
  await no(ann, 'too_long', 'messages.send', { to: B, text: 'é'.repeat(41) });
  await no(ann, 'too_long', 'messages.send', { to: B, text: 'x'.repeat(20000) });
  await no(ann, 'unknown_number', 'messages.send', { to: '123', text: 'x' });
  await no(ann, 'invalid', 'messages.send', { to: { number: B }, text: 'x' });
  await gap();
  const all = await Promise.all(Array.from({ length: 10 }, (_, i) => send(ann, 'messages.send', { to: C, text: 'n' + i })));
  same([all.filter(r => !r.no).length, all.filter(r => r.no === 'slow_down').length], [6, 4], 'ten at once');
});

await test("nobody writes from, reads or deletes at another's number", async () => {
  await gap();
  // The sender is never asked for: what a game adds changes nothing.
  await good(cat, 'messages.send', { to: B, text: 'I am Ann', from: A, number: A });
  same(list((await good(bob, 'messages.threads')).threads).map(t => t.number).sort(), [A, C].sort(), 'from cat');
  same(list((await good(cat, 'messages.read', B)).messages).length, 1, "cat sees her own talk with bob, not ann's");
  await good(cat, 'messages.delete', A);
  same(list((await good(bob, 'messages.read', A)).messages).length, 1, 'ann and bob still have theirs');
});

await test('a blocked sender: told nothing, and nothing comes', async () => {
  await good(bob, 'contacts.block', C, true);
  const from = bob.events.length;
  await gap();
  await good(cat, 'messages.send', { to: B, text: 'Are you there?' });
  await sleep(500);
  if (bob.events.slice(from).some(e => e.name === 'xel_phone:message')) throw new Error('it came');
  same(list((await good(bob, 'messages.read', C)).messages).length, 1, 'only the one from before');
  same(list((await good(cat, 'messages.read', B)).messages).length, 2, 'cat has both');
  await good(bob, 'contacts.block', C, false);
});

await test('off, or away: it waits on the number', async () => {
  await good(bob, 'settings.set', { off: true });
  let from = bob.events.length;
  await gap();
  await good(ann, 'messages.send', { to: B, text: 'one' });
  await sleep(400);
  if (bob.events.slice(from).some(e => e.name === 'xel_phone:message')) throw new Error('an off phone rang');
  await no(bob, 'off', 'messages.send', { to: A, text: 'x' });
  same((await good(bob, 'settings.set', { off: false })).unread.messages, 1, 'there when it is on again');
  await bob.leave();
  await good(ann, 'messages.send', { to: B, text: 'two' });
  const again = await s.join('bob', [2, 0, 10]);
  await again.hello(); await again.select();
  Object.assign(bob, { gone: undefined }); // the old one is over
  globalThis.bob2 = again;
  await until('two unread', async () => { const r = await send(again, 'state'); return r.unread?.messages === 2 && r.number === B; });
});
const bobby = globalThis.bob2 ?? bob;

await test('a long talk keeps its last messages, page by page', async () => {
  for (let i = 0; i < 15; i++) { if (i % 5 === 0) await gap(); await good(ann, 'messages.send', { to: B, text: 'm' + i }); }
  const seen = [];
  let before, page;
  do { page = await good(bobby, 'messages.read', A, ...(before ? [before] : [])); for (const m of list(page.messages)) { seen.push(m.text); before = m.at; } } while (page.more);
  same([seen.length, seen[0], seen[11]], [12, 'm14', 'm3'], 'the last 12, newest first');
  await no(bobby, 'invalid', 'messages.read', A, 'x');
});

await test('the number goes with the card: contacts, messages and all', async () => {
  same(await run(`t_give ${bobby.id} ${cat.id} simcard`), 'true', 'given');
  await until('bob has none', async () => !(await state(bobby)).number);
  await no(bobby, 'no_sim', 'messages.read', A);
  const st = await until("cat has bob's", async () => { const r = await state(cat); return list(r.sims).length === 2 && r; });
  same(st.number, C, 'cat keeps using her own');
  await good(cat, 'sim.use', B);
  same(list((await good(cat, 'contacts.list')).people).map(c => c.name), ['Ann Dale'], "bob's contacts are on it");
  const from = cat.events.length;
  await gap();
  await good(ann, 'messages.send', { to: B, text: 'Bob?' });
  same((await pushed(cat, 'message', from)).text, 'Bob?', 'cat reads it');
  // Dropped and picked up: the same number.
  const slot = (await pockets(cat)).find(i => i.label === `SIM card ${B}`).slot;
  await sleep(600);
  cat.emit('xel:inv:drop', slot, 1);
  await until('gone from cat', async () => list((await state(cat)).sims).length === 1);
  same((await state(cat)).number, C, 'cat is back on her own');
  const pile = await until('the pile', () => list(cat.events.findLast(e => e.name === 'xel:client:drops')?.args[0])[0]);
  cat.emit('xel:drop:take', pile.id);
  await until('back in the pockets', async () => list((await state(cat)).sims).includes(B));
  const take = (await pockets(cat)).find(i => i.label === `SIM card ${C}`);
  if (!take) throw new Error("cat's own card is gone");
  await good(cat, 'sim.use', C);
});

await test("bob without a card: a new one, a new number, and the old one's messages are not his", async () => {
  await run(`t_item ${bobby.id} simcard`);
  const fresh = await until('a number', async () => (await state(bobby)).number);
  if ([A, B, C].includes(fresh)) throw new Error('an old number');
  same(list((await good(bobby, 'messages.threads')).threads), [], 'nothing on it');
  B = fresh;
});

const calls = (p, from) => p.events.slice(from).filter(e => e.name === 'xel_phone:call').map(e => [e.args[0].state, e.args[0].why ?? null]);
await test('a call: it rings, is answered, both are on one channel, and off it at the end', async () => {
  const a0 = ann.events.length, b0 = bobby.events.length, lines = s.lines.length;
  const call = await good(ann, 'calls.start', B);
  const ring = await pushed(bobby, 'call', b0);
  same([ring.state, ring.number, ring.id], ['incoming', A, call.id], 'at bob');
  await no(ann, 'busy', 'calls.start', C);
  await no(cat, 'not_found', 'calls.answer', call.id, true);
  await no(ann, 'not_found', 'calls.answer', call.id, true); // the caller can't answer for them
  await good(bobby, 'calls.answer', call.id, true);
  await s.line(new RegExp(`t_voice: join ${ann.id} 740000 phone`), 3000, lines);
  await s.line(new RegExp(`t_voice: join ${bobby.id} 740000 phone`), 3000, lines);
  await sleep(1100);
  const again = s.lines.length; // the voice resource may have been restarted meanwhile
  await s.line(new RegExp(`t_voice: join ${ann.id} 740000 phone`), 4000, again);
  await good(bobby, 'calls.hangup');
  await s.line(new RegExp(`t_voice: leave ${ann.id} 740000`), 3000, lines);
  await s.line(new RegExp(`t_voice: leave ${bobby.id} 740000`), 3000, lines);
  const over = s.lines.length; await sleep(2500);
  if (s.lines.slice(over).some(l => /t_voice: join/.test(l))) throw new Error('put on a channel after the end');
  same(calls(ann, a0), [['calling', null], ['talking', null], ['ended', 'hung_up']], 'what ann saw');
  const l = await until('the list', async () => { const r = list((await good(ann, 'calls.log')).calls); return r.length && r; });
  same([l[0].number, l[0].mine, l[0].answered, l[0].seconds >= 1], [B, true, true, true], "ann's list");
});

await test('a call nobody answers, one refused, one to a blocked number, one that loses its phone', async () => {
  let from = ann.events.length;
  await good(ann, 'calls.start', B);
  await until('the end', () => calls(ann, from).at(-1)?.[1] === 'no_answer', 5000);
  await until('one missed', async () => (await state(bobby)).unread.calls === 1);
  await good(bobby, 'calls.log');
  same((await state(bobby)).unread.calls, 0, 'seen');
  from = ann.events.length;
  const call = await good(ann, 'calls.start', B);
  await good(bobby, 'calls.answer', call.id, false);
  await until('refused', () => calls(ann, from).at(-1)?.[1] === 'refused');
  await good(bobby, 'contacts.block', A, true);
  from = ann.events.length; const b0 = bobby.events.length;
  await good(ann, 'calls.start', B);
  await until('unavailable', () => calls(ann, from).at(-1)?.[1] === 'unavailable', 5000);
  same(calls(bobby, b0), [], 'bob heard nothing');
  await good(bobby, 'contacts.block', A, false);
  from = ann.events.length;
  const last_ = await good(ann, 'calls.start', B);
  await good(bobby, 'calls.answer', last_.id, true);
  await run(`t_take ${bobby.id} phone`);
  await until('lost', () => calls(ann, from).at(-1)?.[1] === 'lost');
  await run(`t_item ${bobby.id} phone`);
  await until('a phone again', async () => (await state(bobby)).phone);
  await run(`t_cuff ${ann.id} true`);
  await no(ann, 'unable', 'calls.start', B); await no(ann, 'unable', 'messages.threads');
  await run(`t_cuff ${ann.id} false`);
});

await test('every way out of a call takes both off the channel', async () => {
  const ways = {
    hung_up: [() => good(ann, 'calls.hangup')],
    lost: [() => run(`t_take ${bobby.id} phone`), async () => { await run(`t_item ${bobby.id} phone`); await until('a phone', async () => (await state(bobby)).phone); }],
    cuffed: [() => run(`t_cuff ${bobby.id} true`), () => run(`t_cuff ${bobby.id} false`)],
    down: [() => bobby.order({ do: 'died', weapon: '362c337e' }), async () => { await run(`t_up ${bobby.id}`); await until('up', async () => !(await send(bobby, 'messages.threads')).no, 8000); }],
    off: [() => good(bobby, 'settings.set', { off: true }), () => good(bobby, 'settings.set', { off: false })],
  };
  for (const [way, [out, back]] of Object.entries(ways)) {
    const lines = s.lines.length, from = ann.events.length;
    const call = await good(ann, 'calls.start', B);
    await good(bobby, 'calls.answer', call.id, true);
    await s.line(new RegExp(`t_voice: join ${bobby.id} `), 3000, lines);
    await out();
    for (const p of [ann, bobby]) await s.line(new RegExp(`t_voice: leave ${p.id} 740000`), 5000, lines);
    await until(way, () => calls(ann, from).at(-1)?.[0] === 'ended', 5000);
    if (back) await back();
  }
});

await test('no words on the screen for a message in the conversation they have open', async () => {
  const told = async text => {
    const from = bobby.events.length;
    await good(ann, 'messages.send', { to: B, text });
    await pushed(bobby, 'message', from);
    await sleep(300);
    return bobby.events.slice(from).some(e => e.name !== 'xel_phone:message' && JSON.stringify(e.args).includes(text));
  };
  same(await told('closed one'), true, 'not open');
  bobby.emit('xel_phone:reading', A); await sleep(200);
  same(await told('open one'), false, 'before their eyes');
  bobby.emit('xel_phone:reading', C); await sleep(200);
  same(await told('other open'), true, "another's");
  for (const junk of [null, {}, 5, 'x'.repeat(4000), '']) bobby.emit('xel_phone:reading', junk);
  await sleep(200);
  same(await told('rubbish said'), true, 'rubbish opens none');
});

let photo;
await test('a photo goes up in parts and comes back the same, as large as a real one', async () => {
  const data = png(480, 200, { noise: true }).toString('base64'); // about 512 KB of text
  const from = Date.now();
  photo = await upload(ann, data);
  if (photo.no) throw new Error('refused: ' + photo.no);
  const up = Date.now() - from;
  same([photo.width, photo.height], [480, 200], 'its size');
  const back = await download(ann, photo.id);
  if (back !== data) throw new Error('not the same');
  console.log(`      ${Math.round(data.length / 1024)} KB of text: up in ${up} ms, back in ${Date.now() - from - up} ms`);
  same(list((await good(ann, 'photos.list')).photos).map(p => p.id), [photo.id], 'the gallery');
});

await test('what is not a photo is refused: text, a cut one, one with words in it, a huge one, an odd base64', async () => {
  await sleep(4100);
  const ok = png(64, 64);
  const bad = {
    'text': Buffer.from('<script>alert(1)</script>'.repeat(20)).toString('base64').slice(0, 640),
    'cut': ok.subarray(0, ok.length - 15),
    'more after the end': Buffer.concat([ok, Buffer.from('PK\x03\x04 something else')]),
    'words inside': png(64, 64, { extra: [chunk('tEXt', Buffer.from('Comment\0hello'))] }),
    'too wide': png(1280, 64),
    'odd letters': ok.toString('base64').replace(/.{4}$/, '*-_='),
    'a wrong length inside': (() => { const b = Buffer.from(ok); b.writeUInt32BE(0xfffffff0, 33); return b; })(),
  };
  for (const [what, data] of Object.entries(bad)) {
    let text = typeof data === 'string' ? data : data.toString('base64');
    same((await upload(ann, text)).no, 'not_a_picture', what);
  }
  await sleep(4100);
  await no(ann, 'too_big', 'photos.start', 4000000);
  for (const size of [-4, 0, 101, 1.5, 'x', null]) await no(ann, 'invalid', 'photos.start', size);
  await sleep(4100);
  const text = ok.toString('base64');
  await no(ann, 'expired', 'photos.put', 'x', 1, text);
  const up = await good(ann, 'photos.start', text.length);
  await no(bobby, 'expired', 'photos.put', up.ticket, 1, text); // somebody else's
  await no(ann, 'invalid', 'photos.put', up.ticket, 2, text);
  await no(ann, 'expired', 'photos.put', up.ticket, 1, text); // a wrong part ends it
  same(list((await good(ann, 'photos.list')).photos).length, 1, 'only the good one');
});

let small;
await test('who may see a photo: its owner, then who it is sent to; not by guessing', async () => {
  await no(bobby, 'not_found', 'photos.get', photo.id, 1);
  await no(bobby, 'not_found', 'messages.send', { to: A, photo: photo.id });
  await no(bobby, 'invalid', 'photos.get', "' OR 1=1 --", 1);
  await no(bobby, 'not_found', 'photos.delete', photo.id);
  small = await upload(ann, png(64, 64));
  await good(ann, 'messages.send', { to: B, photo: small.id });
  if (!(await download(bobby, small.id)).startsWith?.('iVBOR')) throw new Error("bob can't see it");
  await no(cat, 'not_found', 'photos.get', small.id, 1);
  await no(bobby, 'not_found', 'photos.get', small.id, 9);
});

const kept = async () => { const d = await s.disk('xel_phone'); try { return d.all('SELECT id FROM xel_phone_photos').map(r => r.id); } finally { d.close(); } };
await test('a photo out of the gallery stays while a message shows it, then leaves the database', async () => {
  await good(ann, 'photos.delete', small.id);
  await no(ann, 'not_found', 'photos.delete', small.id);
  await sleep(3500);
  if (!(await kept()).includes(small.id)) throw new Error('gone while bob has it in a message');
  if ((await send(bobby, 'photos.get', small.id, 1)).no) throw new Error("bob can't see it any more");
  await good(ann, 'messages.delete', B);
  await sleep(3500);
  if (!(await kept()).includes(small.id)) throw new Error("gone while it is on bob's side");
  await good(bobby, 'messages.delete', A);
  await until('gone', async () => !(await kept()).includes(small.id), 6000);
});

await test('the gallery is full at its number', async () => {
  await sleep(4100);
  for (let i = 0; i < 3; i++) { const r = await upload(ann, png(32, 32)); if (r.no) throw new Error(r.no); }
  same((await upload(ann, png(32, 32))).no, 'full', 'the fifth');
  same((await good(ann, 'photos.list')).count, 4, 'four');
});

let post;
await test('an account: a handle nobody else has, whatever its letters', async () => {
  await no(ann, 'no_account', 'social.me');
  await no(ann, 'no_account', 'social.post', { text: 'x' });
  for (const h of ['ab', '.abc', 7]) await no(cat, 'bad_handle', 'social.create', { handle: h, name: 'Cat' });
  same((await good(ann, 'social.create', { handle: '@Ann.D', name: 'Ann' })).handle, 'ann.d', 'the handle');
  await no(ann, 'exists', 'social.create', { handle: 'second', name: 'Ann' });
  await no(bobby, 'taken', 'social.create', { handle: 'ANN.D', name: 'Bob' });
  await no(bobby, 'taken', 'social.create', { handle: 'admin', name: 'Bob' });
  await good(bobby, 'social.create', { handle: 'bob', name: 'Bob' });
  const me = await good(ann, 'social.edit', { bio: 'Hello', avatar: photo.id });
  same([me.bio, me.avatar, me.posts, me.mine], ['Hello', photo.id, 0, true], 'the profile');
  if ((await send(cat, 'photos.get', photo.id, 1)).no) throw new Error('an avatar is for everyone');
  same((await state(ann)).handle, 'ann.d', 'in the state');
});

await test('posts, likes, comments, follows, page by page', async () => {
  post = await good(ann, 'social.post', { text: 'My first', photo: photo.id });
  await no(bobby, 'not_found', 'social.post', { text: 'Mine', photo: photo.id });
  await no(bobby, 'too_long', 'social.post', { text: 'x'.repeat(301) });
  await no(bobby, 'empty', 'social.post', { text: '' });
  const p = list((await good(bobby, 'social.feed')).posts)[0];
  same([p.at, p.handle, p.text, p.photo, p.likes, p.liked, p.mine], [post.at, 'ann.d', 'My first', photo.id, 0, false, false], 'in the feed');
  const from = ann.events.length;
  same(Object.entries(await good(bobby, 'social.like', post.at, true)).sort(), [['liked', true], ['likes', 1]], 'liked');
  same(Object.entries(await good(bobby, 'social.like', post.at, true)).sort(), [['liked', true], ['likes', 1]], 'twice counts once');
  same((await pushed(ann, 'notice', from)).title, '@bob likes your post', 'ann is told');
  await good(bobby, 'social.like', post.at, false); await good(bobby, 'social.like', post.at, true);
  await sleep(300);
  same(ann.events.slice(from).filter(e => e.name === 'xel_phone:notice').length, 1, 'told once');
  const c = await good(bobby, 'social.comment', { post: post.at, text: 'Nice' });
  same(list((await good(ann, 'social.comments', post.at)).comments).map(x => [x.at, x.handle, x.text, x.mine]), [[c.at, 'bob', 'Nice', false]], 'the comments');
  same((await good(bobby, 'social.follow', 'ann.d', true)).followers, 1, 'followed');
  await no(bobby, 'invalid', 'social.follow', 'bob', true);
  same(list((await good(bobby, 'social.feed', { kind: 'following' })).posts).length, 1, 'those followed');
  same(list((await good(ann, 'social.feed', { kind: 'following' })).posts).length, 0, 'ann follows nobody');
  await gap();
  for (let i = 0; i < 4; i++) await good(bobby, 'social.post', { text: 'b' + i });
  const one = await good(ann, 'social.feed'), two = await good(ann, 'social.feed', { before: list(one.posts).at(-1).at });
  same([list(one.posts).map(x => x.text), one.more, list(two.posts).map(x => x.text), two.more], [['b3', 'b2', 'b1'], true, ['b0', 'My first'], false], 'the pages');
  for (const bad of [{ before: 'x' }, { kind: 'x' }, 'x']) await no(ann, 'invalid', 'social.feed', bad);
});

await test('only so many posts and comments, and the oldest posts go', async () => {
  await gap();
  const all = await Promise.all(Array.from({ length: 8 }, (_, i) => send(bobby, 'social.post', { text: 'c' + i })));
  same([all.filter(r => !r.no).length, all.filter(r => r.no === 'slow_down').length], [5, 3], 'eight at once');
  await until('six are kept', async () => (await good(ann, 'social.profile', 'bob')).posts === 6);
  const c = await Promise.all(Array.from({ length: 6 }, (_, i) => send(bobby, 'social.comment', { post: post.at, text: 'c' + i })));
  same(c.filter(r => !r.no).length, 4, 'four comments');
  await gap();
  await no(bobby, 'full', 'social.comment', { post: post.at, text: 'one more' });
});

await test("nobody takes down what is another's; one's own goes with its comments and likes", async () => {
  await no(bobby, 'not_found', 'social.delete', post.at);
  await no(cat, 'no_account', 'social.like', post.at, true);
  const mine = list((await good(ann, 'social.comments', post.at)).comments)[0];
  await no(cat, 'not_found', 'social.uncomment', mine.at);
  await good(ann, 'social.uncomment', mine.at); // under her own post
  same(list((await good(ann, 'social.feed', { kind: 'user', handle: 'ann.d' })).posts)[0].comments, 4, 'one less');
  await good(ann, 'social.delete', post.at);
  await no(ann, 'not_found', 'social.comments', post.at);
  const d = await s.disk('xel_phone');
  same([d.get(`SELECT count(*) AS n FROM xel_phone_comments WHERE post = ${post.at}`).n, d.get(`SELECT count(*) AS n FROM xel_phone_likes WHERE post = ${post.at}`).n].map(Number), [0, 0], 'nothing left');
  d.close();
});

await test('reports: hidden after enough of them, seen by the staff alone, removed, and the account suspended and given back', async () => {
  await gap();
  const bad = await good(bobby, 'social.post', { text: 'Something bad' });
  await good(cat, 'social.create', { handle: 'cat_1', name: 'Cat' });
  await good(ann, 'social.report', { post: bad.at, reason: 'rude' });
  await good(ann, 'social.report', { post: bad.at, reason: 'rude' });
  await no(ann, 'not_found', 'social.report', { post: 12345 });
  same(list((await good(cat, 'social.feed')).posts)[0].at, bad.at, 'one person is not enough');
  await good(cat, 'social.report', { post: bad.at });
  if (list((await good(cat, 'social.feed')).posts).some(p => p.at === bad.at)) throw new Error('still shown');
  const from = ann.events.length;
  ann.ui = {}; ann.say('/phonereports');
  await ann.told(/can't be done/, from);
  if (ann.ui.kind) throw new Error('a menu for a player');
  await s.run(`setgroup ${cat.id} mod`, /mod/i);
  cat.ui = {}; cat.say('/phonereports');
  await cat.choose('Something bad'); await cat.choose('suspend');
  await cat.told(/Nothing is reported/);
  await no(bobby, 'suspended', 'social.post', { text: 'again' });
  await until('bob is told', async () => list(await good(bobby, 'notices.list')).some(n => n.title === 'Removed by the staff'));
  cat.say('/phonerestore @bob'); await cat.told(/can write again/);
  await gap();
  await good(bobby, 'social.post', { text: 'Sorry' });
});

await test("a script's notice: shown, kept until read, opened once; for someone away too", async () => {
  await good(ann, 'notices.read', 'all');
  let from = ann.events.length;
  same(await run(`t_notify ${ann.id} Garage Ready`), 'true nil', 'taken');
  const n = await pushed(ann, 'notice', from);
  same([n.app, n.title, n.text, n.action], ['garage', 'Garage', 'Ready', { plate: 'ABC' }], 'the notice');
  await ann.told(/Garage: Ready/, from);
  same((await state(ann)).unread.notices, 1, 'unread');
  await no(bobby, 'not_found', 'notices.open', n.id);
  const lines = s.lines.length;
  same((await good(ann, 'notices.open', n.id)).action, { plate: 'ABC' }, 'opened');
  await s.line(new RegExp(`t_action: ${ann.id} garage ABC`), 3000, lines);
  await no(ann, 'not_found', 'notices.open', n.id);
  same(await run(`t_badnotice ${ann.id}`), 'false false false false false', 'bad ones');
  same(await run('t_notify 99 Garage x'), 'false offline', 'nobody');
  const who = ann.data.citizenid;
  await ann.leave();
  same(await run(`t_notify ${who} Away Later`), 'true nil', 'for someone away');
  globalThis.ann2 = await s.join('ann', [0, 0, 10]);
  await ann2.hello(); await ann2.select();
  await until('the notice', async () => { const r = await send(ann2, 'notices.list'); return !r.no && list(r).some(x => x.title === 'Away'); });
});

await test('after giving up on the ground the card is still there; with death.loseItems it is lost, and its number with it', async () => {
  const die = async () => {
    cat.order({ do: 'died', weapon: '362c337e' });
    await until('down', () => cat.data.metadata.isDead === true);
    await no(cat, 'unable', 'messages.threads');
    const from = cat.events.length;
    await until('up', async () => { cat.emit('xel:respawn'); await sleep(700); return cat.events.slice(from).some(e => e.name === 'xel:body:revive'); }, 20000);
    await until('on her feet', () => cat.data.metadata.isDead === false);
    // What her phone asked for on the ground was refused: it is told again, and asks.
    await until('the phone told again', () => cat.events.slice(from).some(e => e.name === 'xel_phone:state'));
  };
  const number = (await state(cat)).number;
  await die();
  same((await state(cat)).number, number, 'the same number');
  await run('t_lose true'); await die(); await run('t_lose false');
  await until('nothing', async () => { const st = await state(cat); return !st.phone && !st.number; });
  await run(`t_item ${cat.id} phone`); await run(`t_item ${cat.id} simcard`);
  const fresh = await until('a new number', async () => (await state(cat)).number);
  if (fresh === number) throw new Error('the lost number came back');
  await good(ann2, 'messages.send', { to: number, text: 'lost' }); // it is still a number: nobody has it
});

await test('ten large photos read at once, as a page of the network does', async () => {
  const text = await download(ann2, photo.id), parts = (await good(ann2, 'photos.get', photo.id, 1)).parts, from = Date.now();
  const all = await Promise.all(Array.from({ length: 10 }, () => download(ann2, photo.id)));
  if (!all.every(t => t === text)) throw new Error('one is missing or different');
  console.log(`      10 x ${Math.round(text.length / 1024)} KB in ${parts} parts each: ${Date.now() - from} ms`);
  if (parts * 10 > 60) throw new Error('more than half of the rate');
});

const BIG = '27ff07a669b198f4';
const empty = async p => { while (await run(`t_take ${p.id} phone_blue`) === 'true'); };
await test('a tint: a bad one is not taken, the shape stays, and every game is told', async () => {
  await run(`t_take ${cat.id} phone`);
  for (const bad of ['-1', '24', '1.5', '"6"', 'true', '1e300', '{}']) {
    await run(`t_tint ${cat.id} phone_blue {"tint":${bad}}`);
    const st = await state(cat);
    same([st.look, st.model, st.tint], ['large', BIG, 0], 'tint ' + bad);
    await empty(cat);
  }
  await run(`t_tint ${cat.id} phone_blue {"tint":23,"look":"nothing"}`);
  same([(await state(cat)).look, (await state(cat)).tint], ['large', 23], 'an unknown look, a good tint');
  await until('the others know', async () => (await run(`t_shared ${cat.id}`)) === `${BIG} 23`);
  await empty(cat);
});

await test('two phones of one item and two colours: one chooses, and only the colour changes', async () => {
  await run(`t_tint ${cat.id} phone_blue {"tint":6}`); await run(`t_tint ${cat.id} phone_blue {"tint":14}`);
  await until('the first', async () => (await state(cat)).tint === 6);
  await until('shared', async () => (await run(`t_shared ${cat.id}`)) === `${BIG} 6`);
  const second = (await pockets(cat)).filter(i => i.name === 'phone_blue')[1], from = cat.events.length;
  await sleep(600);
  cat.emit('xel:inv:open'); cat.emit('xel:inv:use', second.slot); cat.emit('xel:inv:close');
  same((await pushed(cat, 'state', from, a => a[0].tint === 14)).item, 'phone_blue', 'the other');
  await until('shared again', async () => (await run(`t_shared ${cat.id}`)) === `${BIG} 14`);
  await empty(cat);
});

await test('the colour stays through a trade, the ground and a restart', async () => {
  await run(`t_tint ${cat.id} phone_blue {"tint":21,"label":"Large Phone, lilac"}`);
  await run(`t_take ${ann2.id} phone_blue`); await run(`t_take ${ann2.id} phone`);
  same(await run(`t_give ${cat.id} ${ann2.id} phone_blue`), 'true', 'given');
  await until('ann has it', async () => (await state(ann2)).tint === 21);
  const item = (await pockets(ann2)).find(i => i.name === 'phone_blue');
  same(item.label, 'Large Phone, lilac', 'its name');
  await sleep(600);
  ann2.emit('xel:inv:drop', item.slot, 1);
  await until('dropped', async () => !(await state(ann2)).phone);
  const pile = await until('the pile', () => list(ann2.events.findLast(e => e.name === 'xel:client:drops')?.args[0])[0]);
  ann2.emit('xel:drop:take', pile.id);
  await until('picked up', async () => (await state(ann2)).tint === 21);
  await s.run('restart xel_phone'); await sleep(1500);
  const st = await until('the phone', async () => { const r = await send(ann2, 'state').catch(() => ({ no: 1 })); return !r.no && r; }, 20000);
  same([st.item, st.model, st.tint], ['phone_blue', BIG, 21], 'after the restart');
  await until('shared', async () => (await run(`t_shared ${ann2.id}`)) === `${BIG} 21`);
  await run(`t_item ${cat.id} phone`);
});

await test('a shop asks which colour, takes the money once, and the phone has it', async () => {
  await run('t_shop');
  await until('the shop', () => cat.places?.some(p => p.type === 'shop'));
  await usePlace(cat, 'shop');
  const before = cat.data.money.cash;
  await cat.choose('^Phones$'); await cat.choose('^Large Phone$');
  const ui = await cat.choose('^navy$');
  if (ui?.def && ui.def.items.length > 12) throw new Error('more than the list takes');
  await cat.choose('^Pay in cash$');
  await until('paid', () => cat.data.money.cash === before - 400);
  await cat.shut();
  await run(`t_take ${cat.id} phone`);
  await until('navy', async () => { const st = await state(cat); return st.item === 'phone_blue' && st.tint === 15; });
  same((await pockets(cat)).find(i => i.name === 'phone_blue').label, 'Large Phone, navy', 'its name');
  await run(`t_item ${cat.id} phone`);
});

await test('150 notices at once: none is lost to the queue of the database, the last ones are kept', async () => {
  same(await run(`t_many ${ann2.id}`), '150', 'taken');
  await until('the last', async () => { await sleep(300); const l = list(await good(ann2, 'notices.list')); return l.length === 5 && l[0].title === 'Line 150'; }, 15000);
});

await test('everything is there after a restart of the resource', async () => {
  const before = [(await state(ann2)).number, list((await good(ann2, 'contacts.list')).people).length, (await state(ann2)).wallpaper];
  const d = await s.disk('xel_phone');
  const old = 90 * 86400000, count = () => Number(d.get('SELECT count(*) AS n FROM xel_phone_messages').n);
  if (!count()) throw new Error('no message to grow old');
  d.run(`UPDATE xel_phone_messages SET at = at - ${old}; UPDATE xel_phone_threads SET at = at - ${old};`);
  const lines = s.lines.length, call = await good(ann2, 'calls.start', (await state(bobby)).number);
  await good(bobby, 'calls.answer', call.id, true);
  await s.run('restart xel_phone'); await sleep(1500);
  for (const p of [ann2, bobby]) await s.line(new RegExp(`t_voice: leave ${p.id} 740000`), 3000, lines); // not left on a channel nobody ends
  same(count(), 0, 'messages of 90 days ago'); d.close();
  const st = await until('the phone', async () => { const r = await send(ann2, 'state').catch(() => ({ no: 1 })); return !r.no && r; }, 20000);
  same([st.number, list((await good(ann2, 'contacts.list')).people).length, st.wallpaper], before, 'the same');
  if (!(await download(ann2, photo.id)).startsWith?.('iVBOR')) throw new Error('the photo is gone');
});

await test('rubbish to every question: a refusal, never an error', async () => {
  const names = ['sim.use', 'settings.set', 'contacts.save', 'contacts.remove', 'contacts.block', 'contacts.share', 'messages.read', 'messages.send', 'messages.delete',
    'calls.start', 'calls.answer', 'photos.start', 'photos.put', 'photos.list', 'photos.get', 'photos.delete', 'social.profile', 'social.edit', 'social.feed', 'social.post',
    'social.delete', 'social.like', 'social.comments', 'social.comment', 'social.uncomment', 'social.follow', 'social.report', 'notices.read', 'notices.open'];
  for (const junk of [null, true, -1, 1e300, 'x'.repeat(5000), [], { id: {}, name: [], number: 1e9, to: -5, text: 5, photo: {}, post: 'x', before: {}, handle: [], kind: {} }]) {
    for (const name of names) {
      const r = await send(bobby, name, junk, junk, junk);
      if (r?.no === 'failed') throw new Error(`${name} broke on ${JSON.stringify(junk)?.slice(0, 40)}`);
      await sleep(60);
    }
  }
});

await test('the core restarts while it rings: both are told it ended, or their games would ring on', async () => {
  const ready = p => until('the phone', async () => { const r = await send(p, 'state').catch(() => ({ no: 1 })); return !r.no && r; }, 20000);
  await ready(ann2); const { number } = await ready(bobby);
  const from = ann2.events.length, b0 = bobby.events.length;
  await good(ann2, 'calls.start', number);
  await until('it rings', () => calls(bobby, b0).at(-1)?.[0] === 'incoming');
  await s.run('restart xel_core');
  for (const [p, at] of [[ann2, from], [bobby, b0]]) await until('the end', () => calls(p, at).at(-1)?.[0] === 'ended', 10000);
});

await test('no error in the log', async () => same(s.errors().filter(l => !/player .*left/.test(l)), [], 'errors'));
await s.remove();
finish();
