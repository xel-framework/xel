// xel_drugs: dealers, buyers, doses, overdoses; and games that lie about what was chosen.
// `node tests/drugs.test.mjs [part of a name]`
import { writeFileSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { Server, test, finish, until, sleep } from './harness.mjs';
import { useItem } from './cars.mjs';

// No refusals, always seen, a short bar, five a day.
const SETTINGS = `
Config.useSeconds, Config.pause, Config.dailyStock = 1, 0.2, 5
Config.buyer.refuse, Config.buyer.heat = 0, 1
`;
const s = await new Server({
  ours: ['xel_core', 'xel_drugs'],
  config: 'Config.debug = true\nConfig.start.money = { cash = 0, bank = 0, dirty = 0 }\nConfig.money.max = 100000',
  files: {
    'xel_drugs/config.luau': t => t + SETTINGS,
    // /duty is xel_jobs': a stand-in, so this test needs only the core.
    'xel_drugs/server.luau': t => t + '\nregister_command("t_duty", function(_, w) XEL.thread(function() print("t_duty", XEL.getPlayer(tonumber(w[1])):setDuty(true)) end) end)\n'
      // What xel_grow's benches give: an item with its purity.
      + 'register_command("t_pure", function(_, w) XEL.thread(function() print("t_pure", XEL.getPlayer(tonumber(w[1])):addItem(w[2], 1, { purity = tonumber(w[3]) })) end) end)\n',
  },
}).start();
const DEALER = [0, 0, 10], BUYER = [100, 0, 10], AWAY = [40, 0, 10];
const go = async (p, at) => { p.move(at); await sleep(150); };
const use = async (p, type) => {
  const place = await until(`${p.name} to know of a ${type}`, () => p.places?.find(x => x.type === type));
  await sleep(750);
  p.ui = {};
  p.emit('xel:place:use', place.id);
};
const same = (a, b, what) => { if (a !== b) throw new Error(`${what}: ${a} instead of ${b}`); };
const has = (p, item) => p.data.items[item] ?? 0;
const tox = p => p.data.metadata.xel_drugs?.tox ?? 0;
const play = async (name, at = DEALER) => {
  const p = await s.join(name, at);
  await p.hello();
  return p.create(name[0].toUpperCase() + name.slice(1), 'Dale');
};
// The bar of a dose, answered.
const dose = async (p, item, answer = true) => {
  const from = p.events.length;
  await useItem(p, item);
  const e = await p.next('xel:ui:progress', l => /^Taking/.test(l[1].label), 5000, from);
  await sleep(answer ? e.args[1].ms + 60 : 50);
  p.emit('xel:ui:result', e.args[0], answer);
  return from;
};

await s.line(/XEL .* ready/);
const ann = await play('ann'), bob = await play('bob'), cop = await play('cop', AWAY);
await s.run(`setgroup ${ann.id} admin`, /group admin/);
for (const [at, line] of [[DEALER, 'drug_dealer corner'], [BUYER, 'drug_buyer alley']]) {
  await go(ann, at);
  const from = ann.events.length;
  ann.say('/place add ' + line);
  await ann.told(/^place \d+:/, from);
}
await s.run(`setjob ${cop.id} police 1`, /police/i);
await until('the job', () => cop.data.job.name === 'police');
await s.run(`t_duty ${cop.id}`, /t_duty true/);
await until('duty', () => cop.data.job.onDuty);

await test('no money, no drugs', async () => {
  const from = bob.events.length;
  await use(bob, 'drug_dealer');
  await bob.choose('Meth');
  await bob.fill({ count: 2 });
  await bob.told(/don't have the money/, from);
  same(has(bob, 'meth'), 0, 'meth');
  await bob.shut(); // the menu comes back after each try
});

await test('a purchase, paid in cash', async () => {
  await s.run(`addmoney ${bob.id} cash 1000`, /./);
  await until('his cash', () => bob.data.money.cash === 1000);
  const from = bob.events.length;
  bob.ui = {};
  await use(bob, 'drug_dealer');
  const menu = await bob.choose('Meth');
  if (!/5 more today/.test(menu.def.subtitle)) throw new Error('subtitle: ' + menu.def.subtitle);
  await bob.fill({ count: 3 });
  await bob.told(/bought 3 x Meth for \$180/, from);
  await until('3 meth and $820', () => has(bob, 'meth') === 3 && bob.data.money.cash === 820);
  await bob.shut();
});

await test('a count the form never allowed buys nothing', async () => {
  const from = bob.events.length;
  await use(bob, 'drug_dealer');
  const menu = await bob.choose('Heroin');
  if (!/2 more today/.test(menu.def.subtitle)) throw new Error('subtitle: ' + menu.def.subtitle);
  await bob.fill({ count: 50 });
  await sleep(600);
  same(has(bob, 'heroin'), 0, 'heroin');
  same(bob.data.money.cash, 820, 'cash');
  await bob.shut();
  if (bob.notices(from).some(t => /bought/.test(t))) throw new Error('bought');
});

await test('walking away with the form open', async () => {
  const from = bob.events.length;
  await use(bob, 'drug_dealer');
  await bob.choose('Heroin');
  await until('the form', () => bob.ui.kind === 'dialog');
  await go(bob, AWAY);
  await bob.fill({ count: 1 });
  await bob.told(/walked away/, from);
  same(has(bob, 'heroin'), 0, 'heroin');
  await go(bob, DEALER);
});

await test('so many a day, also after leaving and coming back', async () => {
  let from = bob.events.length;
  await use(bob, 'drug_dealer');
  await bob.choose('Heroin');
  await bob.fill({ count: 2 });
  await bob.told(/bought 2 x Heroin/, from);
  await until('2 heroin', () => has(bob, 'heroin') === 2);
  await sleep(500); // nothing left to buy: no menu comes back
  if (bob.ui.kind) throw new Error('a menu with nothing in stock');
  from = bob.events.length;
  await use(bob, 'drug_dealer');
  await bob.told(/all you get today/, from);
  bob.say('/logout');
  await until('the list', () => bob.characters && !bob.data);
  await sleep(1100);
  await bob.select();
  await go(bob, DEALER);
  from = bob.events.length;
  await use(bob, 'drug_dealer');
  await bob.told(/all you get today/, from);
});

await test('a sale, for dirty money, and the law hears of it', async () => {
  await go(bob, BUYER);
  const from = bob.events.length, heard = cop.events.length;
  await use(bob, 'drug_buyer');
  await bob.choose('3 x Meth');
  await bob.fill({ count: 2 });
  const offer = await until('the offer', () => bob.ui.kind === 'dialog' && bob.ui);
  const price = Number(offer.def.title.match(/\$(\d+)/)[1]);
  if (price < 300 || price > 480) throw new Error('price ' + price);
  await bob.fill({});
  await bob.told(/Sold for/, from);
  await until('1 meth and the money', () => has(bob, 'meth') === 1 && bob.data.money.dirty === price);
  await bob.told(/Someone saw that/, from);
  await cop.told(/reported near alley/, heard);
  if (ann.notices().some(t => /reported near/.test(t))) throw new Error('told someone off duty');
  await bob.shut();
});

await test('saying no to an offer, and asking again, gets the same price', async () => {
  const ask = async () => {
    await use(bob, 'drug_buyer');
    await bob.choose('Heroin');
    await bob.fill({ count: 1 });
    const offer = await until('the offer', () => bob.ui.kind === 'dialog' && bob.ui);
    bob.ui = {};
    bob.emit('xel:ui:result', offer.id, false);
    await bob.shut();
    return offer.def.title;
  };
  const first = await ask();
  same(await ask(), first, 'offer');
  same(has(bob, 'heroin'), 2, 'heroin');
});

await test('a dose: the bar, the item, the effect, the toxicity', async () => {
  const from = await dose(bob, 'meth');
  await bob.told(/Tweaking\. \(60% pure\)/, from); // a dealer's: Config.purity
  await until('no meth', () => has(bob, 'meth') === 0);
  await bob.next('xel_drugs:fx', l => l[0] === 'Drug_Mandy_Spangled' && l[2] === 0.3, 3000, from);
  await until('toxicity 30', () => tox(bob) === 30);
});

await test('a bar stopped takes nothing', async () => {
  const from = await dose(bob, 'heroin', false);
  await bob.told(/put it away/, from);
  await sleep(300);
  same(has(bob, 'heroin'), 2, 'heroin');
  same(tox(bob), 30, 'toxicity');
});

await test('mixing counts more, and too much is an overdose', async () => {
  await s.run(`giveitem ${bob.id} weed 3`, /./);
  await until('weed', () => has(bob, 'weed') === 3);
  await sleep(300);
  let from = await dose(bob, 'weed');
  await bob.told(/Mellow/, from);
  await until('toxicity 37.5', () => Math.abs(tox(bob) - 37.5) < 0.2);
  // Heroin after weed: 40 x 1.5 = 60 more, about 97: a warning. One more is too much.
  await sleep(300);
  from = await dose(bob, 'heroin');
  await bob.told(/don't feel well/, from);
  await sleep(300);
  from = await dose(bob, 'heroin');
  await bob.told(/heart is racing/, from);
  await bob.next('xel_drugs:overdose', () => true, 3000, from);
});

await test('going down: half of each drug lost, toxicity gone', async () => {
  // Their game reports the death, as health.set(0) makes it.
  const from = bob.events.length;
  bob.order({ do: 'died', weapon: '362c337e' });
  await until('bob down', () => bob.data.metadata.isDead);
  await bob.told(/lost 1 x Weed/, from);
  await until('1 weed and no toxicity', () => has(bob, 'weed') === 1 && has(bob, 'heroin') === 0 && tox(bob) === 0);
  await s.run(`revive ${bob.id}`);
  await until('bob up', () => !bob.data.metadata.isDead);
});

await test('the purity of the stack used', async () => {
  await s.run(`t_pure ${bob.id} ecstasy 90`, /t_pure true/);
  await until('the pills', () => has(bob, 'ecstasy') === 1);
  await sleep(300);
  const from = await dose(bob, 'ecstasy');
  await bob.told(/Loose\. \(90% pure\)/, from);
  await until('no pills', () => has(bob, 'ecstasy') === 0);
});

await test('nothing to sell', async () => {
  const carl = await play('carl', BUYER);
  const from = carl.events.length;
  await use(carl, 'drug_buyer');
  await carl.told(/nothing they want/, from);
});

await test('a buyer who says no, and then nobody deals', async () => {
  const file = join(s.dir, 'resources/xel_drugs/config.luau');
  writeFileSync(file, readFileSync(file, 'utf8') + '\nConfig.buyer.refuse = 1\n');
  await s.run('restart xel_drugs', /xel_drugs/);
  await sleep(1500);
  let from = bob.events.length;
  await use(bob, 'drug_buyer');
  await bob.choose('Weed');
  await bob.fill({ count: 1 });
  await bob.told(/Get lost/, from);
  same(has(bob, 'weed'), 1, 'weed');
  from = bob.events.length;
  await use(bob, 'drug_buyer');
  await bob.told(/Nobody here wants/, from);
});

await test('no errors', async () => {
  const bad = s.errors();
  if (bad.length) throw new Error(bad.join('\n'));
});

await s.remove();
finish();
