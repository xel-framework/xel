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
Config.messages.history, Config.messages.rate = 3, { 500, 10 }
Config.calls.ring, Config.calls.rate = 1, { 500, 10 }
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
const threads = async p => list((await good(p, 'messages.threads')).threads).map(t => t.number);
const texts = async (p, n) => list((await good(p, 'messages.read', n)).messages).map(m => m.text);
const titles = async p => list(await good(p, 'notices.list')).map(n => n.title);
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

await run(`t_item ${cat.id} duffelbag`); // thirteen cards and a phone: six places don't take them
let cards = [];
await test('strangers with many SIM cards push out nothing, and one may write to as many new people as one likes', async () => {
  await good(ann, 'contacts.save', { name: 'Bob', number: n.bob });
  await wrote(bob, n.ann, 'From a friend');
  for (let i = 0; i < 5; i++) await wrote(dan, n.ann, 'd' + i);
  for (let i = 0; i < 12; i++) { cards.push(await card(cat)); await wrote(cat, n.ann, 'spam ' + i); }
  same(await threads(ann), [...cards].reverse().concat(n.dan, n.bob), 'her conversations');
  same([await texts(ann, n.bob), await texts(ann, n.dan)], [['From a friend'], ['d4', 'd3', 'd2']], 'what is in them');
  for (const one of cards) await wrote(ann, one, 'Not interested');
  same((await threads(ann)).length, 14, 'after she answered');
});

await test('a blocked sender sees no difference, and nothing comes', async () => {
  await good(cat, 'sim.use', cards[0]);
  await wrote(cat, n.bob, 'hello');
  await good(bob, 'contacts.block', cards[0], true);
  await good(bob, 'messages.delete', cards[0]);
  for (let i = 0; i < 4; i++) await wrote(cat, n.bob, 'b' + i);
  same((await threads(bob)).includes(cards[0]), false, 'nothing came');
  same(list((await good(bob, 'contacts.blocked')).people).map(p => [p.number, p.blocked]), [[cards[0], true]], 'and can be found again');
  same((await good(bob, 'messages.read', cards[0])).person.blocked, true, 'blocked');
});

await test('calls: strangers who ring again and again leave every other call in the list', async () => {
  await ring(bob, n.ann); await ring(ann, n.dan);
  for (const one of cards.slice(0, 4)) { await good(cat, 'sim.use', one); await ring(cat, n.ann); }
  await ring(ann, n.dan); await sleep(300);
  same(list((await good(ann, 'calls.log')).calls).map(c => c.number), [n.dan, cards[3], cards[2], cards[1], cards[0], n.dan, n.bob], 'her list');
});

// Every page of a list, one after the other: what is in them, the slowest answer and the largest.
const pages = async (p, name, key, next, ...first) => {
  const all = [], most = { ms: 0, bytes: 0, pages: 0 };
  for (let cursor, page; !page || page.more;) {
    const from = performance.now();
    page = await good(p, name, ...first, ...(cursor === undefined ? [] : [cursor]));
    most.ms = Math.max(most.ms, Math.round(performance.now() - from)); most.bytes = Math.max(most.bytes, JSON.stringify(page).length); most.pages++;
    const rows = list(page[key]);
    if (rows.length > 22 || !rows.length && page.more) throw new Error(`${name}: a page of ${rows.length}`);
    all.push(...rows); cursor = rows.at(-1)?.[next];
  }
  console.log(`      ${name}: ${all.length} in ${most.pages} pages, ${most.ms} ms and ${most.bytes} bytes at most`);
  return all;
};
const again = async () => {
  await s.run('restart xel_phone'); await sleep(1500);
  await until('the phone', async () => { const r = await send(dan, 'state').catch(() => ({ no: 1 })); return !r.no; }, 20000);
};

await test('500 contacts and 500 conversations with strangers: every one is reached, page by page, and found by a part of its name or number', async () => {
  const many = 'WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 500)';
  await edit(`INSERT INTO xel_phone_numbers(digits, number, at) ${many} SELECT '530' || (1000 + i), '530-' || (1000 + i), 1 FROM n;
    INSERT INTO xel_phone_numbers(digits, number, at) ${many} SELECT '540' || (1000 + i), '540-' || (1000 + i), 1 FROM n;
    INSERT INTO xel_phone_book(id, number, other, name, sort) ${many} SELECT 'seed00000000' || (1000 + i), '${n.dan}', '530-' || (1000 + i), 'Client ' || (1500 - i), 'client ' || (1500 - i) FROM n;
    INSERT INTO xel_phone_threads(number, other, at, mine, body, photo, unread) ${many} SELECT '${n.dan}', '540-' || (1000 + i), ${Date.now()} - i * 1000, 0, 'A taxi please, as soon as you can, to the harbour, for four people and their bags, and thank you', 0, 1 FROM n;
    INSERT INTO xel_phone_messages(number, other, at, mine, body) SELECT number, other, at, mine, body FROM xel_phone_threads WHERE number = '${n.dan}' AND other LIKE '540-%';`);
  await again();
  for (const [name, number] of [['Élodie', n.ann], ['zoé', n.bob], ['100%_sure!', cards[0]], ['Zoe', cards[1]]]) await good(dan, 'contacts.save', { name, number });
  const people = await pages(dan, 'contacts.list', 'people', 'number');
  same([people.length, new Set(people.map(p => p.number)).size], [504, 504], 'contacts, each once');
  same([people[0].name, people[1].name, people[500].name, people[501].name, ...people.slice(502).map(p => p.name).sort()], ['100%_sure!', 'Client 1000', 'Client 1499', 'Élodie', 'Zoe', 'zoé'], 'by the alphabet');
  const talks = await pages(dan, 'messages.threads', 'threads', 'at');
  same([talks.length, new Set(talks.map(t => t.number)).size, talks.every((t, i) => !i || t.at < talks[i - 1].at)], [501, 501, true], 'conversations, the newest first');
  same((await state(dan)).unread.messages, 500, 'unread');
  const found = async (text, ...after) => { const r = await good(dan, 'contacts.find', text, ...after); return [list(r.people).map(p => p.name ?? p.number), r.exact ?? null]; };
  same(await found('elod'), [['Élodie'], n.ann], 'without its accent');
  same(await found('ÉLODIE'), [['Élodie'], n.ann], 'in capitals');
  same((await found('zoe'))[1], null, 'two of that name');
  same(await found('100%'), [['100%_sure!'], cards[0]], 'a sign that means something to a database');
  same((await found('%'))[0], ['100%_sure!'], 'the sign alone'); same((await found('_'))[0], ['100%_sure!'], 'and another'); same(await found("' OR 1=1"), [[], null], 'an order');
  same(await found('Client 1234'), [['Client 1234'], '530-1266'], 'a whole name');
  same((await found('client'))[0].length, 22, 'a page');
  same((await pages(dan, 'contacts.find', 'people', 'number', 'client')).length, 500, 'all of those');
  same(await found('540-1499'), [['540-1499'], '540-1499'], 'nobody\'s number');
  same(await found('5401 49'), [Array.from({ length: 10 }, (_, i) => '540-149' + i), null], 'the start of a number');
  same(await found(n.cat), [[], n.cat], 'a number they never wrote to');
  for (const bad of [[], ['   '], [{ a: 1 }], ['x'.repeat(500)]]) if (!(await send(dan, 'contacts.find', ...bad)).no) throw new Error('taken: ' + JSON.stringify(bad));
  for (const [name, bad] of [['messages.threads', 'x'], ['messages.threads', {}], ['contacts.list', 5], ['contacts.list', 'x'.repeat(99)], ['contacts.blocked', {}], ['calls.log', 'x']]) await no(dan, 'invalid', name, bad);
  await no(dan, 'invalid', 'contacts.find', 'a', 5);
  // The last one of a page is deleted while they look at it: the next one still comes.
  const page = list((await good(dan, 'contacts.list')).people), last_ = page.at(-1);
  await good(dan, 'contacts.remove', last_.id);
  if ((await good(dan, 'contacts.list', last_.number)).no) throw new Error('refused');
  for (let i = 0; i < 25; i++) await good(dan, 'contacts.block', '530-' + (1001 + i), true);
  same((await pages(dan, 'contacts.blocked', 'people', 'number')).length, 25, 'blocked');
  same(list((await good(dan, 'contacts.find', '530-1002')).people).map(p => p.blocked), [true], 'and it is said');
  await wrote(dan, '540-1500', 'On my way');
  same([(await threads(dan))[0], await texts(dan, '540-1500')].flat()[0], '540-1500', 'the oldest one, answered, comes first');
});

await test('messages and calls go by their age alone', async () => {
  const old = 61 * 86400000;
  await edit(`UPDATE xel_phone_threads SET at = at - ${old} WHERE number = '${n.dan}' AND other LIKE '540-14%'; UPDATE xel_phone_messages SET at = at - ${old} WHERE number = '${n.dan}' AND other LIKE '540-14%';
    UPDATE xel_phone_calls SET at = at - ${old} WHERE number = '${n.ann}' AND other = '${n.bob}'`);
  await again(); await sleep(500);
  same([await count('xel_phone_threads', `number = '${n.dan}'`), await count('xel_phone_messages', `number = '${n.dan}' AND other LIKE '540-14%'`), list((await good(ann, 'calls.log')).calls).length], [401, 0, 6], 'what is left');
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
