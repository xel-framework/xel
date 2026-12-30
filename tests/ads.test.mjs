/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Small ads: who hears them, who pays, and what an ad can't look like. `node tests/ads.test.mjs`
import { test, finish, until, sleep } from './harness.mjs';
import { boot, play } from './cars.mjs';

const GAP = 1.2;
const s = await boot({
  ours: ['xel_core', 'xel_chat', 'xel_ads'],
  probe: `
go("t_give", function(w) return XEL.society.add(w[1], tonumber(w[2]), "test") end)
go("t_cuff", function(w) return XEL.getPlayer(tonumber(w[1])):setMeta("cuffed", w[2] == "true") end)
`,
  settings: {
    xel_ads: t => t + `
Config.gap, Config.most, Config.keep = ${GAP}, 3, 4
register_command("most", function(_, words) Config.most = tonumber(words[1]) print("most " .. words[1]) end)
`,
  },
});
const same = (a, b, what) => { if (a !== b) throw new Error(`${what}: ${JSON.stringify(a)} instead of ${JSON.stringify(b)}`); };
let ann = await play(s, 'ann', [0, 0, 10]);
const bob = await play(s, 'bob', [5000, 0, 10]), mod = await play(s, 'mod', [0, 9, 10]);
const bank = p => p.data.money.bank;
const company = async name => Number((await s.run(`t_money ${name}`, /t_money: (-?\d+)/))[1]);
const ads = (p, from) => p.events.slice(from).filter(e => e.name === 'chat:add' && e.args[0].tag?.text === 'Ad').map(e => e.args[0]);
const told = async (p, text, pattern) => { const from = p.events.length; p.say(text); await p.told(pattern, from); };
const pause = () => sleep(GAP * 1000 + 100);
// Puts an ad out, and gives what bob, far away, reads of it.
const ad = async (p, text, how = '/ad') => {
  await pause();
  const from = bob.events.length, mine = p.events.length;
  p.say(`${how} ${text}`);
  await p.told(/ is out/, mine);
  return until('the ad', () => ads(bob, from)[0]);
};
const silent = async (p, text, pattern) => {
  const from = bob.events.length;
  await told(p, text, pattern);
  await sleep(200);
  if (ads(bob, from).length) throw new Error('it went out');
};
const list = async p => { await sleep(550); p.ui = {}; p.say('/ads'); return until('the list', () => p.ui.kind === 'menu' && p.ui); };
const open = async (p, name) => { await list(p); await p.choose(name); return until('the ad', () => p.ui.kind === 'menu' && p.ui); };

await test('an ad reaches everyone, with a name and a number, and is paid once', async () => {
  await told(ann, '/ads', /There are no ads/);
  const line = await ad(ann, 'Red bicycle for sale');
  same(line.author, `Ann Dale (#${ann.id})`, 'from'); same(line.text, 'Red bicycle for sale', 'text'); same(line.kind, 'system', 'kind');
  await until('paid', () => bank(ann) === 4950);
});

await test('too soon after another, whoever it is from, costs nothing', async () => {
  await silent(bob, '/ad me too', /just put out an ad/);
  same(bank(bob), 5000, 'bob\'s bank');
});

await test('an ad can\'t pass for something else', async () => {
  await s.run('most 50', /most 50/);
  for (const [typed, read] of [
    ['  [Admin]   the server   closes ', '(Admin) the server closes'],
    ['one\u2028two\u202Eeerht\u200B\u00A0\u00A0\u00A0four\uFEFF', 'one twoeerht four'],
    ['tab\there\u0007', 'tab here'],
    ['z' + '\u0301'.repeat(40) + 'algo', 'z\u0301\u0301algo'],
    ['{price} %1 <b>x</b>', '{price} %1 <b>x</b>'],
    ['Été à l\'île, 日本', 'Été à l\'île, 日本'],
  ]) same((await ad(bob, typed)).text, read, 'read');
  await pause();
  const before = bank(bob);
  await silent(bob, '/ad ' + 'x'.repeat(151), /too long/);
  await silent(bob, '/ad ' + 'é'.repeat(151), /too long/);
  await silent(bob, '/ad \u200B\u2800\u3164', /Write what it should say/);
  same(bank(bob), before, 'bob\'s bank');
  await ad(bob, 'é'.repeat(150));
  await s.run('most 3', /most 3/);
});

await test('no money, no ad; cash when the bank is empty', async () => {
  await s.run(`setmoney ${mod.id} bank 0`); await s.run(`setmoney ${mod.id} cash 60`);
  await until('60 left', () => bank(mod) === 0 && mod.data.money.cash === 60);
  await ad(mod, 'first');
  await until('10 left', () => mod.data.money.cash === 10);
  await pause();
  await silent(mod, '/ad second', /You don't have it/);
  same(mod.data.money.cash, 10, 'cash');
  await ad(ann, 'a refusal doesn\'t keep others waiting');
});

await test('two at once: one goes, one is paid', async () => {
  await pause();
  const from = bob.events.length, before = bank(ann);
  ann.say('/ad twice'); ann.say('/ad twice');
  await sleep(600);
  same(ads(bob, from).length, 1, 'ads'); same(bank(ann), before - 50, 'bank');
});

await test('three an hour, also after leaving and with another character', async () => {
  await pause();
  await silent(ann, '/ad a fourth', /3 ads in 60 minutes is the most\. The next one in (59|60) min/);
  await ann.leave(); await sleep(500);
  ann = await s.join('ann', [0, 0, 10]);
  await ann.hello();
  await ann.create('Other', 'Dale');
  await silent(ann, '/ad a fourth', /3 ads in 60 minutes/);
});

await test('a company: its name and colour, and it pays', async () => {
  await silent(ann, '/advert hello', /no ads of its own/);
  await s.run(`setjob ${ann.id} mechanic 0`, /mechanic/i);
  await until('the job', () => ann.data.job.name === 'mechanic');
  await silent(ann, '/advert hello', /grade doesn't let you/);
  await s.run(`setjob ${ann.id} mechanic 1`, /mechanic/i);
  await silent(ann, '/advert hello', /off duty/);
  await s.run(`t_duty ${ann.id}`, /t_duty: true/);
  await silent(ann, '/advert hello', /company can't pay/);
  await s.run('t_give mechanic 30', /t_give: /);
  const before = bank(ann), line = await ad(ann, 'Repairs all day', '/advert');
  same(line.author, `Mechanic (#${ann.id})`, 'from'); same(JSON.stringify(line.color), '[240,140,60]', 'colour');
  same(await company('mechanic'), 10, 'the company'); same(bank(ann), before, 'her bank');
  await pause();
  await silent(ann, '/advert again', /company can't pay/);
  same(await company('mechanic'), 10, 'the company');
});

await test('in handcuffs or down: none', async () => {
  await s.run(`t_cuff ${ann.id} true`, /t_cuff: true/);
  await silent(ann, '/advert help', /in your state/); await silent(ann, '/ad help', /in your state/);
  await s.run(`t_cuff ${ann.id} false`, /t_cuff: true/);
});

await test('/ads: the newest first, only the last ones, and how to reach them', async () => {
  const ui = await list(bob);
  same(ui.def.items.length, 4, 'rows');
  same(ui.def.items[0].label, `Mechanic (#${ann.id})`, 'the newest'); same(ui.def.items[0].description, 'Repairs all day', 'text');
  // Ann's first character is away: no number, which could be someone else's by now.
  same(ui.def.items[1].label, 'Ann Dale', 'one who left');
  const one = await open(bob, '^Mechanic');
  same(one.def.items[1].label, `Write to them: /w ${ann.id}`, 'reach'); same(one.def.items.length, 2, 'bob\'s choices');
  same((await open(bob, '^Ann Dale')).def.items[1].label, 'They are not here now.', 'away');
});

await test('/ads: one step back, and all of it closed', async () => {
  await open(bob, '^Mechanic');
  same((await bob.back()).def.title, 'Ads', 'one step back');
  await bob.choose('^Ann Dale'); await bob.shut();
});

await test('only the staff, or who wrote it, takes one down', async () => {
  let ui = await open(bob, '^Mechanic');
  for (const lie of [3, 1, 'remove', { value: 'remove' }]) bob.emit('xel:ui:result', ui.id, lie);
  await sleep(300);
  same((await list(bob)).def.items.length, 4, 'rows');
  await s.run(`setgroup ${mod.id} mod`, /group mod/);
  // Demoted with the menu open.
  await open(mod, '^Mechanic');
  await s.run(`setgroup ${mod.id} user`, /group user/);
  let from = mod.events.length;
  await mod.choose('Take it down'); await mod.told(/not allowed/, from);
  await s.run(`setgroup ${mod.id} mod`, /group mod/);
  // Two at once: the second one is told.
  await open(mod, '^Mechanic'); await open(ann, '^Mechanic');
  const a = ann.events.length; from = mod.events.length;
  await mod.choose('Take it down');
  await mod.told(/off the list/, from); await ann.told(/staff took your ad down/, a);
  await ann.choose('Take it down'); await ann.told(/gone already/, a);
  same((await list(bob)).def.items.length, 3, 'rows');
});

await test('gone right after sending: paid and out, or neither', async () => {
  await s.run('most 50', /most 50/);
  for (let i = 0; i < 3; i++) {
    await pause();
    const from = bob.events.length, before = bank(ann), id = ann.data.citizenid;
    ann.say('/ad bye'); await ann.leave(); await sleep(500);
    const out = ads(bob, from).length;
    ann = await s.join('ann', [0, 0, 10]);
    await ann.hello();
    if (!ann.data) await ann.select(ann.characters.list.findIndex(c => c.citizenid === id));
    same(bank(ann), before - out * 50, `with ${out} out, the bank`);
  }
});

// The app in the game's phone: what xel_phone asks and gets.
let asks = 0;
const phone = async (p, resource, ...go) => { await sleep(520); const id = `t${++asks}`, from = p.events.length; p.emit(`xel:cb:${resource}`, id, 'phone', ...go); return (await p.next(`xel:cbr:${resource}`, x => x[0] === id, 8000, from)).args[2]; };
await test('the app in the phone: placed from it, read, and taken down by who wrote it only', async () => {
  await s.run('most 50', /most/);
  await sleep(GAP * 1000);
  let from = ann.events.length;
  await phone(ann, 'xel_ads', 'new');
  await until('the form', () => ann.ui.kind === 'dialog');
  await ann.fill({ text: 'A green kayak' });
  await ann.told(/Your ad is out/, from);
  const home = await phone(bob, 'xel_ads'), row = home.rows.find(r => /green kayak/.test(r.text));
  if (!row) throw new Error(JSON.stringify(home));
  const page = await phone(bob, 'xel_ads', row.go), his = JSON.stringify(page);
  if (!page.deep || !/A green kayak/.test(his) || /remove:/.test(his)) throw new Error(his);
  const gone = row.go.replace('ad:', 'remove:');
  from = bob.events.length;
  await phone(bob, 'xel_ads', gone);
  await bob.told(/not allowed/, from);
  if (!JSON.stringify(await phone(ann, 'xel_ads', row.go)).includes(gone)) throw new Error('she can\'t take hers down');
  if (JSON.stringify(await phone(ann, 'xel_ads', gone)).includes('green kayak')) throw new Error('still there');
  for (const junk of [7, {}, 'ad:', 'ad:999999', 'remove:x', 'x'.repeat(500)]) if (!(await phone(bob, 'xel_ads', junk))?.name) throw new Error(`no answer to ${JSON.stringify(junk)}`);
});

await test('no script error', async () => {
  if (s.errors().length) throw new Error(s.errors().join('\n      '));
});
await s.remove();
finish();
