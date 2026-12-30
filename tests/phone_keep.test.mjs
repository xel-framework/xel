/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// What somebody keeps in their phone, and others who try to push it out: with many SIM cards, calls, likes, comments.
// `node tests/phone_keep.test.mjs [part of a name]`
import { test, finish, until, sleep } from './harness.mjs';
import { boot, play } from './cars.mjs';

const s = await boot({
  ours: ['xel_core', 'xel_phone'],
  config: 'Config.start.items = {}',
  files: {
    'xel_phone/server_config.luau': t => t + `
Config.messages.threads, Config.messages.strangers, Config.messages.history = 3, 2, 3
Config.messages.rate, Config.messages.first = { 500, 10 }, { 4, 3 }
Config.calls.ring, Config.calls.rate, Config.calls.log, Config.calls.strangers = 1, { 500, 10 }, 3, 2
Config.notices.max, Config.notices.network = 5, 2
Config.social.postRate, Config.social.commentRate = { 500, 10 }, { 500, 10 }
Config.social.comments, Config.social.commentsEach = 6, 3
Config.contacts.pause = 1
Config.reads = { 5000, 10 }
`,
  },
  probe: `
go("t_item", function(w) return XEL.getPlayer(tonumber(w[1])):addItem(w[2], 1) end)
go("t_notify", function(w) return tostring((call("xel_phone", "notify", tonumber(w[1]), { title = w[2], app = w[3] }))) end)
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
const no = async (p, reason, name, ...args) => same((await send(p, name, ...args)).no, reason, `${name} ${JSON.stringify(args).slice(0, 80)}`);
const run = line => s.run(line, new RegExp(`${line.split(' ')[0]}: (.*)`)).then(m => m[1]);
const state = p => good(p, 'state');
const edit = async sql => { const d = await s.disk('xel_phone'); d.run(sql); d.close(); };
const count = async (table, where) => { const d = await s.disk('xel_phone'); try { return Number(d.get(`SELECT count(*) AS n FROM ${table} WHERE ${where}`).n); } finally { d.close(); } };
const threads = async p => list(await good(p, 'messages.threads')).map(t => t.number);
const texts = async (p, n) => list((await good(p, 'messages.read', n)).messages).map(m => m.text);
const titles = async p => list(await good(p, 'notices.list')).map(n => n.title);
const gap = () => sleep(3100); // past Config.messages.first
const wrote = (p, to, text) => good(p, 'messages.send', { to, text });
// Another cheap card, in use: its number.
const card = async p => {
  const had = list((await state(p)).sims);
  await run(`t_item ${p.id} simcard`);
  const fresh = await until('a new number', async () => list((await state(p)).sims).find(n => !had.includes(n)));
  await good(p, 'sim.use', fresh);
  return fresh;
};
const ring = async (p, to) => {
  const from = p.events.length;
  await good(p, 'calls.start', to);
  await until('the end', () => p.events.slice(from).some(e => e.name === 'xel_phone:call' && e.args[0].state === 'ended'), 5000);
};

const ann = await play(s, 'ann', [0, 0, 10]), bob = await play(s, 'bob', [1, 0, 10]), cat = await play(s, 'cat', [2, 0, 10]), dan = await play(s, 'dan', [3, 0, 10]);
const n = {};
for (const p of [ann, bob, cat, dan]) { await run(`t_item ${p.id} phone`); n[p.name] = await until('a number', async () => (await state(p)).number); }

let cards = [];
await test('a stranger with many SIM cards pushes out neither a contact nor somebody one has answered', async () => {
  await good(ann, 'contacts.save', { name: 'Bob', number: n.bob });
  await wrote(bob, n.ann, 'From a friend');
  await wrote(dan, n.ann, 'Is it for sale?');
  await wrote(ann, n.dan, 'Yes');
  for (let i = 0; i < 4; i++) await wrote(dan, n.ann, 'd' + i); // her answer isn't among the last three any more
  for (let i = 0; i < 6; i++) { if (i % 3 === 0) await gap(); cards.push(await card(cat)); await wrote(cat, n.ann, 'spam ' + i); }
  same(await threads(ann), [cards[5], cards[4], n.dan, n.bob], 'her conversations');
  same([await texts(ann, n.bob), await texts(ann, n.dan)], [['From a friend'], ['d3', 'd2', 'd1']], 'what is in them');
  same(list(await good(ann, 'messages.threads')).map(t => t.known), [false, false, true, true], 'known or not');
  same([await count('xel_phone_threads', `number = '${n.ann}'`), await count('xel_phone_messages', `number = '${n.ann}'`)], [4, 6], 'nothing else is left of the others');
});

await test('first messages to new people are counted by character: other cards change nothing, and people one knows still get theirs', async () => {
  await gap();
  const fresh = [];
  for (let i = 0; i < 5; i++) fresh.push(await card(dan));
  await sleep(3100);
  for (let i = 0; i < 4; i++) { await good(dan, 'sim.use', fresh[i]); await wrote(dan, n.bob, 'x' + i); }
  await good(dan, 'sim.use', fresh[4]);
  await no(dan, 'too_many_new', 'messages.send', { to: n.bob, text: 'one more' });
  same((await state(dan)).words.too_many_new.length > 10, true, 'its words');
  await good(dan, 'sim.use', fresh[3]);
  await wrote(dan, n.bob, 'again'); // there is a conversation already
  await good(dan, 'sim.use', n.dan);
  await wrote(dan, n.ann, 'to somebody who answered');
  await good(dan, 'sim.use', fresh[4]);
  await gap();
  await wrote(dan, n.bob, 'later');
  await good(dan, 'sim.use', n.dan);
});

await test('a blocked sender sees no difference, whatever the other did with the conversation', async () => {
  await gap();
  await good(cat, 'sim.use', cards[0]);
  await wrote(cat, n.bob, 'hello');
  await good(bob, 'contacts.block', cards[0], true);
  await good(bob, 'messages.delete', cards[0]);
  for (let i = 0; i < 8; i++) await wrote(cat, n.bob, 'b' + i);
  same((await threads(bob)).includes(cards[0]), false, 'nothing came');
});

await test('a contact taken off, or given another number: the conversation is still kept; deleted, it is a stranger again', async () => {
  const c = list((await good(ann, 'contacts.list')).contacts)[0];
  await good(ann, 'contacts.remove', c.id);
  await gap();
  for (const one of [cards[1], cards[2], cards[3]]) { await good(cat, 'sim.use', one); await wrote(cat, n.ann, 'more'); }
  same((await threads(ann)).includes(n.bob), true, "bob's");
  const again = await good(ann, 'contacts.save', { name: 'Bob', number: n.bob });
  await good(ann, 'contacts.save', { id: again.id, name: 'Bob', number: cards[5] });
  same(await count('xel_phone_known', `number = '${n.ann}' AND other = '${n.bob}'`), 1, 'known');
  await good(ann, 'contacts.remove', again.id);
  await good(ann, 'messages.delete', n.bob);
  same(await count('xel_phone_known', `number = '${n.ann}' AND other = '${n.bob}'`), 0, 'not any more');
  await wrote(bob, n.ann, 'Hello?');
  same(list(await good(ann, 'messages.threads')).find(t => t.number === n.bob).known, false, 'a stranger');
});

await test('one\'s own conversations have a limit too: the oldest goes as one writes to somebody new', async () => {
  await gap();
  for (const one of [cards[0], cards[1], cards[2]]) await wrote(ann, one, 'mine');
  const known = list(await good(ann, 'messages.threads')).filter(t => t.known).map(t => t.number);
  same(known, [cards[2], cards[1], cards[0]], 'the last three');
});

await test('conversations from before this: all of them stay, however many strangers write', async () => {
  await edit(`DELETE FROM xel_phone_threads WHERE number = '${n.ann}'; DELETE FROM xel_phone_messages WHERE number = '${n.ann}';
    DROP TABLE xel_phone_known; ` + [1, 2, 3].map(i => `INSERT INTO xel_phone_threads(number, other, at, mine, body, photo, unread) VALUES('${n.ann}', '500-000${i}', ${1.7e12 + Date.now() % 1e9 + 1e11 + i}, 0, 'old ${i}', 0, 1);
    INSERT INTO xel_phone_messages(number, other, at, mine, body) VALUES('${n.ann}', '500-000${i}', ${1.7e12 + Date.now() % 1e9 + 1e11 + i}, 0, 'old ${i}');`).join(' '));
  await s.run('restart xel_phone'); await sleep(1500);
  await until('the phone', async () => { const r = await send(cat, 'state').catch(() => ({ no: 1 })); return !r.no; }, 20000);
  for (const one of [cards[3], cards[4], cards[5]]) { await good(cat, 'sim.use', one); await wrote(cat, n.ann, 'new'); }
  same((await threads(ann)).filter(t => t.startsWith('500-000')).sort(), ['500-0001', '500-0002', '500-0003'], 'the old ones');
  same((await threads(ann)).length, 5, 'and two strangers');
});

await test('calls: a stranger who rings again and again leaves the calls one made, and those of people one knows', async () => {
  await good(ann, 'contacts.save', { name: 'Bob', number: n.bob });
  await ring(bob, n.ann); await ring(ann, n.dan);
  for (const one of [cards[0], cards[1], cards[2], cards[3]]) { await good(cat, 'sim.use', one); await ring(cat, n.ann); }
  await sleep(300);
  same(list(await good(ann, 'calls.log')).map(c => c.number), [cards[3], cards[2], n.dan, n.bob], 'her list');
  await ring(ann, n.dan); await ring(ann, n.dan); await sleep(300);
  same(list(await good(ann, 'calls.log')).map(c => c.number), [n.dan, n.dan, cards[3], cards[2], n.dan], 'the oldest of her own goes');
});

const posts = [];
await test('likes, comments and follows push out no other notice, nor one of the staff', async () => {
  for (const p of [ann, bob, cat, dan]) await good(p, 'social.create', { handle: p.name + '_1', name: p.name });
  for (let i = 0; i < 5; i++) posts.push((await good(ann, 'social.post', { text: 'p' + i })).at);
  await s.run(`setgroup ${bob.id} mod`, /mod/i);
  const bad = await good(ann, 'social.post', { text: 'bad' });
  await run(`t_notify ${ann.id} Garage garage`);
  await good(bob, 'social.delete', bad.at);
  await until('both', async () => (await titles(ann)).length === 2);
  for (const at of posts) await good(cat, 'social.like', at, true);
  await good(cat, 'social.comment', { post: posts[0], text: 'hm' });
  await good(cat, 'social.follow', 'ann_1', true);
  await until('the last', async () => (await titles(ann))[0] === '@cat_1 follows you');
  same((await titles(ann)).sort(), ['@cat_1 commented on your post', '@cat_1 follows you', 'Garage', 'Removed by the staff'], 'her notices');
  for (let i = 0; i < 6; i++) await run(`t_notify ${ann.id} Bill${i} bills`);
  await until('the last', async () => (await titles(ann))[0] === 'Bill5');
  same((await titles(ann)).sort(), ['@cat_1 commented on your post', '@cat_1 follows you', 'Bill1', 'Bill2', 'Bill3', 'Bill4', 'Bill5'], 'and the other way round');
});

await test('notices from before this: none goes but the oldest of the network, little by little, and never one of the staff', async () => {
  await good(ann, 'notices.read', 'all');
  const row = (i, title) => `INSERT INTO xel_phone_notices(id, citizenid, app, title, at) VALUES('old0000000000${100 + i}', '${ann.data.citizenid}', 'social', '${title}', ${1.7e12 + i});`;
  await edit(row(0, 'Removed by the staff') + [1, 2, 3, 4, 5, 6].map(i => row(i, 'like ' + i)).join(' '));
  await s.run('restart xel_phone'); await sleep(1500);
  await until('the phone', async () => { const r = await send(cat, 'state').catch(() => ({ no: 1 })); return !r.no; }, 20000);
  await good(dan, 'social.like', posts[0], true);
  await until('it came', async () => (await titles(ann))[0] === '@dan_1 likes your post');
  same(await titles(ann), ['@dan_1 likes your post', 'like 6', 'like 5', 'like 4', 'like 3', 'Removed by the staff'], 'her notices');
});

await test('some notices read, by their names: no other goes, nor one of somebody else', async () => {
  const mine = list(await good(ann, 'notices.list')), before = mine.length;
  await no(cat, 'invalid', 'notices.read', []);
  await good(cat, 'notices.read', [mine[0].id, mine[1].id]);
  same((await titles(ann)).length, before, "cat's word for ann's");
  for (const bad of [[mine[0].id, 5], [mine[0].id, "' OR 1=1 --"], { a: mine[0].id }, Array(300).fill(mine[0].id)]) await no(ann, 'invalid', 'notices.read', bad);
  await good(ann, 'notices.read', [mine[0].id, mine[1].id]);
  same((await titles(ann)), mine.slice(2).map(m => m.title), 'the rest');
});

await test('one person can\'t fill the comments of a post: the others still have room, and whoever posted it', async () => {
  const at = posts[1];
  for (let i = 0; i < 3; i++) await good(cat, 'social.comment', { post: at, text: 'c' + i });
  await no(cat, 'full', 'social.comment', { post: at, text: 'more' });
  await good(dan, 'social.comment', { post: at, text: 'Me too' });
  for (let i = 0; i < 2; i++) await good(ann, 'social.comment', { post: at, text: 'a' + i });
  await no(ann, 'full', 'social.comment', { post: at, text: 'six already' });
});

await test('no error in the log', async () => same(s.errors().filter(l => !/player .*left/.test(l)), [], 'errors'));
await s.remove();
finish();
