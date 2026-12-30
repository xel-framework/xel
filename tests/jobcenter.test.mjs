/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The job center: public jobs, applications, and a public job that gets an owner. `node tests/jobcenter.test.mjs [part of a name]`
import { Server, test, finish, until, sleep } from './harness.mjs';

const s = await new Server({
  ours: ['xel_core', 'xel_chat', 'xel_jobcenter', 'xel_fishing', 'xel_jobs'],
  stocks: [],
  config: 'Config.debug = true\nConfig.paycheck.minutes = 600',
  files: {
    'xel_jobcenter/config.luau': t => t.replace('pause = 300', 'pause = 6').replace('applications = 3', 'applications = 2'),
    'xel_jobcenter/server.luau': t => t + `
on("xel:ready", function() XEL.thread(function() XEL.addPlace({ type = "jobcenter", name = "main", x = 0, y = 0, z = 10 }) XEL.addPlace({ type = "fish_market", name = "main", x = 50, y = 0, z = 10 }) end) end)
XEL.registerCommand("t_money", { args = { { name = "job", type = "string" } } }, function(_, a) print("t_money: " .. tostring(XEL.society.balance(a.job))) end)`,
  },
}).start();
await s.line(/XEL .* ready/);

const told = async (p, pattern, act) => { const from = p.events.length; await act(); return p.told(pattern, from); };
const menu = (p, title) => until(`${p.name} to see "${title}"`, () => p.ui.kind === 'menu' && title.test(p.ui.def.title) && p.ui);
const labels = ui => ui.def.items.map(i => i.label);
const place = type => until('the place', () => ann.places?.find(x => x.type === type));
const center = async p => { p.move([0, 0, 10]); await sleep(900); p.ui = {}; p.emit('xel:place:use', (await place('jobcenter')).id); return menu(p, /^Job center$/); };
const shut = async p => { for (let i = 0; i < 4; i++) { if (p.ui.id) { const { id } = p.ui; p.ui = {}; p.emit('xel:ui:result', id, false); } await sleep(150); } };
const company = async job => Number((await s.run('t_money ' + job, /t_money: (\d+)/))[1]);
const open = async (p, job) => { await center(p); await p.choose('^' + job + '$'); return menu(p, new RegExp('^' + job + '$')); };
const arrive = async (name, first) => { const p = await s.join(name, [0, 0, 10]); await p.hello(); if (!p.data) await (p.characters.list.length ? p.select(0) : p.create(first, 'Moss')); return p; };
let ann, bob, cat;

await test('what there is: public jobs, companies, and no more than that', async () => {
  ann = await s.join('ann', [0, 0, 10]); await ann.hello(); await ann.create('Ann', 'Moss');
  bob = await arrive('bob', 'Bob'); cat = await arrive('cat', 'Cat');
  const l = labels(await center(ann));
  if (l[0] !== 'Public jobs' || !l.includes('Fisher') || l.indexOf('Fisher') > l.indexOf('Companies that hire') || l.indexOf('Police') < l.indexOf('Companies that hire') || l.includes('Leave my job')) throw new Error(l.join());
  await shut(ann);
});

await test('a public job is taken at once, at its lowest grade; not two in a row, and not from afar', async () => {
  await open(ann, 'Fisher');
  await told(ann, /You work as Fisher now\. You can start right away/, () => ann.choose('Take this job'));
  if (ann.data.job.name !== 'fisher' || ann.data.job.grade.level !== 0) throw new Error(JSON.stringify(ann.data.job));
  await shut(ann);
  await open(ann, 'Taxi');
  await told(ann, /changed jobs a moment ago/, () => ann.choose('Take this job'));
  await shut(ann);
  await open(bob, 'Fisher'); bob.move([90, 0, 10]); await sleep(900);
  await told(bob, /walked away/, () => bob.choose('Take this job'));
  if (bob.data.job.name !== 'unemployed') throw new Error('hired from afar');
  await shut(bob);
});

await test('its work fills the company account, on top of the pay, with no duty to go on', async () => {
  const sell = async p => { await s.run(`giveitem ${p.id} duffelbag`, /duffelbag/); await s.run(`giveitem ${p.id} fish 10`, /fish/); p.move([50, 0, 10]); await sleep(1100); p.ui = {}; p.emit('xel:place:use', (await place('fish_market')).id); return told(p, /Sold for/, () => p.choose('Sell everything')); };
  const before = await company('fisher');
  if (!ann.data.job.onDuty) throw new Error('not at work');
  const cash = ann.data.money.cash, text = await sell(ann), paid = Number(text.match(/\$([\d,]+)/)[1].replace(',', ''));
  await until('the money', () => ann.data.money.cash === cash + paid);
  const part = await until('the part', async () => await company('fisher') || null);
  if (await company('fisher') !== before + Math.floor(paid / 10)) throw new Error(`${paid} paid, ${await company('fisher')} for the company`);
  const other = await company('fisher'); await sell(bob); await sleep(300);
  if (await company('fisher') !== other) throw new Error('someone else feeds it');
});

await test('a company nobody runs cannot be joined', async () => {
  const l = labels(await open(bob, 'Police'));
  if (!l.some(x => /Nobody runs it/.test(x)) || l.some(x => /Apply|Take/.test(x))) throw new Error(l.join());
  await shut(bob);
});

await test('once someone owns the public job, it is applied for; who worked there stays, and the account is theirs', async () => {
  await s.run(`setjob ${cat.id} fisher 1`, /Fisher|fisher/);
  const l = labels(await open(bob, 'Fisher'));
  if (l.includes('Take this job') || !l.includes('Apply')) throw new Error(l.join());
  const from = cat.events.length;
  await bob.choose('Apply');
  await told(bob, /went to Fisher/, () => bob.fill({ text: 'I love fish' }));
  await cat.told(/Bob Moss applied/, from);
  if (ann.data.job.name !== 'fisher' || await company('fisher') <= 0) throw new Error('lost');
  await shut(bob);
  const again = labels(await open(bob, 'Fisher'));
  if (again.includes('Apply') || !again.some(x => /not answered yet/.test(x))) throw new Error(again.join());
  await shut(bob);
});

await test('an employee does not read applications; the boss hires, and they start at the center', async () => {
  await told(ann, /Only the boss/, () => ann.say('/applications'));
  cat.ui = {}; cat.say('/applications');
  const ui = await menu(cat, /My company: Fisher/);
  if (!ui.def.items.some(i => i.label === 'Bob Moss' && /love fish/.test(i.description))) throw new Error(JSON.stringify(ui.def.items));
  await cat.choose('Bob Moss'); await menu(cat, /^Bob Moss$/);
  const from = bob.events.length;
  await cat.choose('Hire as Deckhand');
  await bob.told(/wants to hire you/, from);
  await shut(cat);
  if (bob.data.job.name !== 'unemployed') throw new Error('hired without coming');
  await open(bob, 'Fisher');
  await told(bob, /You work as Fisher now/, () => bob.choose('Start now'));
  if (bob.data.job.grade.level !== 0) throw new Error('grade');
  await shut(bob);
});

await test('the boss says who they are and stops hiring; a refusal is told', async () => {
  await sleep(2100);
  await center(bob); await bob.choose('Leave my job');
  await told(bob, /no job any more/, async () => { await until('the question', () => bob.ui.kind === 'dialog'); await bob.fill({}); });
  await shut(bob);
  await open(bob, 'Fisher'); await bob.choose('Apply'); await told(bob, /went to Fisher/, () => bob.fill({ text: 'Me again' })); await shut(bob);
  cat.ui = {}; cat.say('/applications'); await menu(cat, /My company/); await cat.choose('Bob Moss'); await menu(cat, /^Bob Moss$/);
  const from = bob.events.length;
  await cat.choose('Refuse'); await bob.told(/did not keep/, from);
  await menu(cat, /My company/); await cat.choose('What people read'); await told(cat, /Changed/, () => cat.fill({ text: 'Best nets in town' }));
  await menu(cat, /My company/); await cat.choose('We are hiring'); await menu(cat, /My company/); await shut(cat);
  const l = labels(await open(bob, 'Fisher'));
  if (!l.includes('Best nets in town') || !l.some(x => /not hiring now/.test(x)) || l.includes('Apply')) throw new Error(l.join());
  await shut(bob);
});

await test('an offer waits for someone who is away and through a restart; the owner leaves and the job is public again', async () => {
  cat.ui = {}; cat.say('/applications'); await menu(cat, /My company/); await cat.choose('not hiring'); await shut(cat);
  await open(bob, 'Fisher'); await bob.choose('Apply'); await told(bob, /went to Fisher/, () => bob.fill({ text: 'Third time' })); await shut(bob);
  await bob.leave(); await sleep(500);
  cat.ui = {}; cat.say('/applications'); await menu(cat, /My company/); await cat.choose('Bob Moss'); await menu(cat, /^Bob Moss$/); await cat.choose('Hire as'); await cat.told(/was told/); await shut(cat);
  await s.run('restart xel_jobcenter', /xel_jobcenter .*started/); await sleep(1500);
  bob = await s.join('bob', [0, 0, 10]); const from = bob.events.length; await bob.hello(); if (!bob.data) await bob.select(0);
  await bob.told(/wants to hire you/, from);
  await s.run(`setjob ${cat.id} unemployed`, /nemployed/);
  const l = labels(await open(bob, 'Fisher'));
  if (!l.includes('Take this job')) throw new Error(l.join());
  await shut(bob);
});

await test('no word of complaint', async () => { if (s.errors().length) throw new Error(s.errors().join('\n      ')); });
await s.remove();
finish();
