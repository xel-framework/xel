/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The game's own money kept at the character's: what a player's game may and may not do to it. The test player says
// what the platform's `wallet` resource would. `node tests/wallet.test.mjs [part of a name]`
import { readFileSync } from 'node:fs';
import { Server, test, finish, until, sleep } from './harness.mjs';

const s = await new Server({ ours: ['xel_core', 'xel_shops'], config: 'Config.money.game = true\nConfig.weapons.most = false\nConfig.start.money = { cash = 500, bank = 2500, dirty = 40 }\n' + `
if register_command then
	register_command("t_owners", function() print("owners " .. tostring(type(net.ask) == "function" or type(vehicle_ids) == "function")) end)
	register_command("t_needs", function(_, w)
		local c = Core.sessions[tonumber(w[1])].character
		Core.characters.setMeta(c, "hunger", tonumber(w[2]))
		Core.characters.setMeta(c, "thirst", tonumber(w[3]))
		print("needs set")
	end)
	register_command("t_licence", function(_, w)
		Core.characters.setMeta(Core.sessions[tonumber(w[1])].character, "licences", { weapon = w[2] ~= "no" })
		print("licence set")
	end)
	register_command("t_has", function(_, w)
		local n = 0
		for _, item in Core.sessions[tonumber(w[1])].character.inventory.items do
			n += item.name == w[2] and item.count or 0
		end
		print("has " .. n)
	end)
	register_command("t_busted", function(_, w) emit("player_busted", player(tonumber(w[1])), { wanted = 1 }) print("busted") end)
	register_command("t_death", function(_, w)
		Config.death.enabled, Config.death.seconds = w[1] == "on", tonumber(w[2])
		print("death set")
	end)
	register_command("t_most", function(_, w)
		Config.weapons.most = w[1] == "on" and { handguns = 2, longGuns = 2, thrown = 10 } or false
		print("most set")
	end)
	register_command("t_give", function(_, w)
		print("given", Core.inventory.add(Core.sessions[tonumber(w[1])].character.inventory, w[2], 1))
	end)
	register_command("t_bag", function(_, w) -- a gun from the pockets into the bag they carry
		XEL.thread(function()
			local inv = Core.sessions[tonumber(w[1])].character.inventory
			local bag = Core.inventory.carried(inv)
			for slot, item in table.clone(inv.items) do
				if item.name == w[2] then
					print("bagged", Core.inventory.move(inv, slot, bag, 1, 1))
				end
			end
		end)
	end)
	register_command("t_room", function(_, w)
		Config.inventory.apart.weapons = tonumber(w[1])
		print("room set")
	end)
	register_command("t_clear", function(_, w)
		print("cleared", Core.inventory.remove(Core.sessions[tonumber(w[1])].character.inventory, w[2], 1))
	end)
end
` }).start();
await s.line(/XEL .* ready/);
const ann = await s.join('ann');
await ann.hello();
const balances = (from = 0) => ann.events.slice(from).filter(e => e.name === 'wallet:accounts').map(e => e.args[0]);
const has = async (cash, bank, what) => {
  await until(what, () => ann.data.money.cash === cash && ann.data.money.bank === bank).catch(e => { throw new Error(`${e.message}: ${JSON.stringify(ann.data.money)}`); });
  if (ann.data.money.dirty !== 40) throw new Error(`marked money: ${ann.data.money.dirty}`);
};
// Says what the game did, and waits for the balances that come back.
async function game(cash, bank, what = 'Game') {
  const from = ann.events.length;
  ann.emit('wallet:game', cash, bank, what);
  await until('the balances', () => balances(from).length > 0);
  await sleep(120);
  return balances(from).at(-1);
}

await test('a server without the wallet resource is told what is missing', () => s.line(/the platform's `wallet` resource isn't running/, 20000));

await test('nothing before a character is played, whatever their game says', async () => {
  ann.emit('wallet:hello'); ann.emit('wallet:game', -100, 0, 'Game');
  await sleep(400);
  if (balances().length) throw new Error('balances sent to nobody');
});

await test('the balances come with the character, and after each payment', async () => {
  await ann.create('Ann', 'Dale');
  await until('the first balances', () => balances().length > 0);
  const first = balances().at(-1);
  if (first.cash !== 500 || first.bank !== 2500 || 'dirty' in first) throw new Error(JSON.stringify(first));
  const from = ann.events.length;
  await s.run(`addmoney ${ann.id} cash 100`, /\+\$100 cash/);
  await until('the new balance', () => balances(from).at(-1)?.cash === 600);
  await s.run(`addmoney ${ann.id} dirty 5`, /dirty/);
  await s.run(`removemoney ${ann.id} dirty 5`, /dirty/);
});

await test('a purchase, a pump and an ATM are booked', async () => {
  await game(-50, 0); await has(550, 2500, 'the purchase');
  await game(-20, -30, 'Fuel'); await has(530, 2470, 'the pump');
  await game(200, -200, 'ATM'); await has(730, 2270, 'the withdrawal');
  await game(-230, 230, 'ATM'); await has(500, 2500, 'the deposit');
});

await test('a deposit and a purchase in one report; a withdrawal with something earned', async () => {
  await game(-150, 100); await has(350, 2600, 'both');
  const back = await game(400, -100); await has(450, 2500, 'the withdrawal alone');
  if (back.cash !== 450 || back.bank !== 2500) throw new Error(JSON.stringify(back));
});

await test('what the game gives is never added, and is put back', async () => {
  for (const [cash, bank] of [[1000, 0], [0, 1000], [5, 5], [1e9, 1e9]]) {
    const back = await game(cash, bank);
    if (back.cash !== 450 || back.bank !== 2500) throw new Error(JSON.stringify(back));
  }
  await has(450, 2500, 'the same money');
});

await test('more than they have: down to nothing, never below, and no money made by moving it', async () => {
  await game(-5000, 5000, 'ATM'); await has(0, 2950, 'the deposit of what there was');
  await game(9999, -9999, 'ATM'); await has(2950, 0, 'the withdrawal of what there was');
  await game(-99999, -5); await has(0, 0, 'all spent');
  await s.run(`addmoney ${ann.id} cash 300`, /\+\$300 cash/);
});

await test('all they have, to the dollar, is a payment like another: nothing comes back', async () => {
  const left = await game(-300, 0);
  // The oldest platform tells a new body the same way: there it is put back (wallet.luau), and nothing is booked.
  if ((await s.run('t_owners', /owners (\w+)/))[1] === 'false') {
    if (left.cash !== 300) throw new Error(`not put back: ${JSON.stringify(left)}`);
    return has(300, 0, 'the same money');
  }
  if (left.cash !== 0) throw new Error(JSON.stringify(left));
  await has(0, 0, 'the last dollar spent');
  await s.run(`addmoney ${ann.id} cash 300`, /\+\$300 cash/);
});

const logs = from => s.lines.slice(from).filter(l => l.includes('[staff] gun shop:'));
// Only their game says that a gun was bought and is gone: a changed one would have the money and the gun.
await test('a gun of a counter: taken off, no money back, one line for the staff and one for the player', async () => {
  const gun = (weapon = '1b06d571') => ann.order({ do: 'hold', weapon });
  const at = s.lines.length;
  await game(-120, 0); await has(180, 0, 'the price');
  gun();
  await ann.told(/\$120 paid doesn't come back by itself: ask the staff/); await has(180, 0, 'nothing back');
  await s.line(/\[staff\] gun shop: #\d+ Ann Dale \(\w+\) paid \$120 in cash and \$0 by bank .* taken off: away from the gun shops/, 3000, at);
  await sleep(2500); await has(180, 0, 'nor later'); // still in the hand: taken off again
  // The same gun paid again: that payment is in the log too, and once.
  await s.run(`addmoney ${ann.id} cash 120`, /\+\$120 cash/);
  gun('5595784f'); await sleep(3200); await game(-100, 0); gun(); await sleep(1700);
  if (logs(at).length !== 2 || !/paid \$100 in cash/.test(logs(at)[1])) throw new Error(logs(at).join('\n'));
  await s.run(`addmoney ${ann.id} cash 70`, /\+\$70 cash/); await has(270, 0, 'as the staff gives');
  gun('5595784f'); await sleep(3200); // bare hands
  gun('13a8dc79'); await sleep(400);
  ann.emit('wallet:game', -70, 0, 'Game'); // another gun, its price told just after it
  await sleep(1000); await has(200, 0, 'nor for this one');
  await s.run(`addmoney ${ann.id} cash 70`, /\+\$70 cash/);
  gun('5595784f'); await sleep(3200);
  await game(-50, 0, 'Fuel'); gun('362c337e'); await sleep(1500); await has(220, 0, 'petrol is not a gun');
  gun('5595784f'); await s.run(`addmoney ${ann.id} cash 80`, /\+\$80 cash/);
});

await test('the game\'s food and drink fill the needs, ten portions of each in ten minutes', async () => {
  const need = async (hunger, thirst, what) => {
    const near = (is, wanted) => Math.abs(is - wanted) < 2; // they go down by themselves once a minute
    await until(what, () => near(ann.data.metadata.hunger, hunger) && near(ann.data.metadata.thirst, thirst))
      .catch(e => { throw new Error(`${e.message}: ${ann.data.metadata.hunger}, ${ann.data.metadata.thirst}`); });
  };
  await s.run(`t_needs ${ann.id} 40 40`, /needs set/); await need(40, 40, 'hungry');
  // A game that doesn't say what is eaten: something cheap from a shelf counts once it is paid.
  const cash = ann.data.money.cash;
  await s.run(`addmoney ${ann.id} cash 73`, /cash/); await until('the money', () => ann.data.money.cash === cash + 73);
  await game(-3, 0); await need(55, 50, 'chips from a shelf');
  await game(-60, 0); await game(-10, 0, 'Fuel'); await sleep(300); await need(55, 50, 'neither a shirt nor petrol');
  await until('it is paid', () => ann.data.money.cash === cash);
  await s.run(`t_needs ${ann.id} 40 40`, /needs set/); await need(40, 40, 'hungry again');
  // One that does: only what it says is eaten.
  ann.emit('xel:body:consumed', 'food'); await need(55, 40, 'a portion of food');
  ann.emit('xel:body:consumed', 'drink'); await need(55, 60, 'a drink');
  ann.emit('xel:body:consumed', 'alcohol'); await need(55, 65, 'a beer');
  for (const bad of ['other', 'most', 5, null, { food: 1 }]) ann.emit('xel:body:consumed', bad);
  await sleep(300); await need(55, 65, 'nothing for what is neither');
  await s.run(`t_needs ${ann.id} 0 0`, /needs set/);
  await s.run(`addmoney ${ann.id} cash 3`, /cash/); await game(-3, 0); await sleep(300); await need(0, 0, 'bought, not eaten yet');
  // Hunger and thirst are counted apart, and what changes nothing isn't: a meal of many bites leaves room for the drink.
  for (let i = 0; i < 30; i++) ann.emit('xel:body:consumed', 'food');
  await sleep(500); await need(100, 0, 'full'); ann.emit('xel:body:consumed', 'drink'); await need(100, 20, 'the drink after the meal');
  await s.run(`t_needs ${ann.id} 0 0`, /needs set/);
  for (let i = 0; i < 5; i++) { ann.emit('xel:body:consumed', 'drink'); await sleep(50); }
  await need(0, 100, 'thirst filled'); await s.run(`t_needs ${ann.id} 0 0`, /needs set/); // nine by now: one more
  for (let i = 0; i < 30; i++) ann.emit('xel:body:consumed', 'drink');
  await sleep(500); await s.run(`t_needs ${ann.id} 0 0`, /needs set/);
  ann.emit('xel:body:consumed', 'drink');
  await sleep(300); await need(0, 0, 'no more than ten in ten minutes');
  await s.run(`t_needs ${ann.id} 100 100`, /needs set/);
});

await test('at a gun shop of the city: the gun paid is the item, with a licence; else the staff decides', async () => {
  const gun = weapon => ann.order({ do: 'hold', weapon });
  const COUNTER = [-755.8, 654.9, 3.6], before = [ann.data.money.cash, ann.data.money.bank];
  const was = ann.at;
  await s.run(`addmoney ${ann.id} cash 2000`, /cash/); await s.run(`addmoney ${ann.id} bank 3000`, /bank/);
  await has(before[0] + 2000, before[1] + 3000, 'the money');
  ann.move(COUNTER); await sleep(400);
  await game(-900, 0); gun('362c337e');
  await ann.told(/You need a weapon licence.*\$900 paid doesn't come back/); await has(before[0] + 1100, before[1] + 3000, 'no licence');
  gun('5595784f'); await sleep(4500);
  await s.run(`t_licence ${ann.id}`, /licence set/);
  await game(-20, 0); gun('362c337e'); await ann.told(/Only weapons in your pockets/); await sleep(1500);
  if (await s.run(`t_has ${ann.id} pistol`, /has (\d+)/).then(m => m[1] !== '0')) throw new Error('a pistol for twenty dollars');
  gun('5595784f'); await sleep(4500);
  const [cash, bank] = [ann.data.money.cash, ann.data.money.bank];
  await game(-400, -500); gun('362c337e');
  await ann.told(/ES9 pistol: in your pockets, for \$900/); await has(cash - 400, bank - 500, 'paid, half from the bank');
  await s.run(`t_has ${ann.id} pistol`, /has 1/);
  await sleep(2500); await s.run(`t_has ${ann.id} pistol`, /has 1/); // still in the hand: not a second one
  await s.run(`t_clear ${ann.id} pistol`, /cleared/); gun('5595784f'); await sleep(2500);
  ann.move(was ?? [0, 0, 10]); await sleep(400);
  await game(-700, -200); gun('63701876');
  await ann.told(/\$900 paid doesn't come back/); await has(cash - 1100, bank - 700, 'away from a counter');
  gun('5595784f'); await sleep(1500);
  await s.run(`setmoney ${ann.id} cash ${before[0]}`, /cash/); await s.run(`setmoney ${ann.id} bank ${before[1]}`, /bank/);
  await has(before[0], before[1], 'as before');
});

const shelves = readFileSync(new URL('../resources/xel_shops/config.luau', import.meta.url), 'utf8');
// Their game reads its own locker, and says what is new there: a gun bought there never has to come to the hand.
await test('at a gun shop: what is hidden, and the guns of the locker as items', async () => {
  const told = (from = 0) => ann.events.slice(from).filter(e => e.name === 'xel:counter').map(e => e.args);
  const drops = from => ann.events.slice(from).filter(e => e.name === 'xel:counter:drop').map(e => e.args[0]);
  const count = async name => +(await s.run(`t_has ${ann.id} ${name}`, /has (\d+)/))[1];
  const PISTOL = 0x362c337e, WCR1 = 0x40c2bfb8, M1922 = 0x63701876, was = ann.at;
  await s.run(`addmoney ${ann.id} cash 5000`, /cash/); await s.run(`addmoney ${ann.id} bank 5000`, /bank/);
  await s.run(`t_licence ${ann.id} no`, /licence set/); await sleep(1500);
  const from = ann.events.length, [cash, bank] = [ann.data.money.cash, ann.data.money.bank];
  ann.move([-755.8, 654.9, 3.6]);
  await until('the shop', () => told(from).length > 0, 4000);
  const [here, off] = told(from).at(-1);
  if (here !== true || !off.includes('362c337e')) throw new Error('without a licence the pistol shows');
  if (!off.includes('c24e18bf')) throw new Error('a grenade shows');
  const price = name => +new RegExp(`name = "${name}", price = (\\d+)`).exec(shelves)[1];
  const tags = () => told(from).at(-1)[3];
  if (off.some(gun => gun in tags())) throw new Error('a price for what is hidden');
  await ann.told(/only shows you what needs none/, from);
  ann.emit('xel:counter:reads');
  // Paid all the same (a platform that hides nothing): the gun leaves the locker, and the staff decides.
  await game(-900, 0); ann.emit('xel:counter:new', PISTOL);
  await until('it leaves the locker', () => drops(from).includes(PISTOL), 5000); await has(cash - 900, bank, 'no licence');
  await s.run(`addmoney ${ann.id} cash 900`, /cash/);
  if (!drops(from).includes(PISTOL)) throw new Error('it stays in the locker');
  await s.run(`t_licence ${ann.id}`, /licence set/);
  await until('the pistol to show', () => !told(from).at(-1)[1].includes('362c337e'), 4000);
  if (tags()['362c337e'] !== price('pistol') || tags()['40c2bfb8'] !== price('revolver_wcr1') || tags()['c4eef685'] !== price('pistol')) throw new Error(`the prices of xel_shops: ${JSON.stringify(tags())}`);
  // The gun, whichever is told first.
  let at = ann.events.length;
  ann.emit('xel:counter:new', PISTOL); await sleep(700); await game(-450, -450);
  await ann.told(/ES9 pistol: in your pockets, for \$900/, at); await has(cash - 450, bank - 450, 'paid from both');
  if (await count('pistol') !== 1 || drops(at).length) throw new Error('not one pistol');
  await until('the pistol as theirs', () => told(at).at(-1)?.[2].includes('362c337e'), 4000);
  // In the hand too ("buy and equip"): not a second one, and no money back.
  ann.order({ do: 'hold', weapon: '362c337e' }); await sleep(1800);
  // Rounds from the shelf there: more of them in the gun, which nothing else but XEL can do (tests/guns.test.mjs).
  const rounds = async (n, are) => { ann.emit('xel:rounds:left', '362c337e', n); await sleep(700); if (ann.data.metadata.rounds?.pistol !== are) throw new Error(`${n} rounds: ${ann.data.metadata.rounds?.pistol}`); };
  await rounds(17, 17); await rounds(100, 100); await rounds(9000, 100);
  // Their game numbers what it says: past the moment of the payment, more is taken out, unless another payment comes.
  const seq = () => ann.events.findLast(e => e.name === 'xel:rounds:count').args[3], asked = from => ann.events.slice(from).filter(e => e.name === 'xel:rounds:count' && typeof e.args[1] === 'number').map(e => e.args[1]);
  const says = async (n, are) => { ann.emit('xel:rounds:left', '362c337e', n, 250, seq()); await sleep(700); if (ann.data.metadata.rounds?.pistol !== are) throw new Error(`${n} said: ${ann.data.metadata.rounds?.pistol}, not ${are}`); };
  await sleep(32000); let from2 = ann.events.length;
  await says(120, 100); if (asked(from2).length) throw new Error('taken out before a payment had time to come');
  await game(-30, 0); await until('asked again once paid', () => ann.events.slice(from2).some(e => e.name === 'xel:rounds:again')); await says(120, 120);
  await s.run(`addmoney ${ann.id} cash 30`, /cash/); await sleep(32000); from2 = ann.events.length;
  await says(150, 120); await sleep(21000); if (!ann.events.slice(from2).some(e => e.name === 'xel:rounds:again')) throw new Error('never asked again');
  await says(150, 120); if (asked(from2).at(-1) !== 120) throw new Error('never paid, and still in the gun'); await ann.told(/weren't paid for/, from2);
  ann.order({ do: 'hold', weapon: '5595784f' });
  if (await count('pistol') !== 1) throw new Error('two pistols');
  // Two at once, paid in one report.
  at = ann.events.length;
  await game(-1550, 0); ann.emit('xel:counter:new', WCR1); ann.emit('xel:counter:new', M1922);
  await ann.told(/WCR1 revolver: in your pockets/, at); await ann.told(/1922 pistol: in your pockets/, at); await has(cash - 2000, bank - 450, 'both paid');
  // As many handguns as one may have: the gun leaves the locker, and both the player and the staff read why.
  at = ann.events.length; const line = s.lines.length;
  await s.run('t_most on', /most set/); await s.run(`addmoney ${ann.id} cash 900`, /cash/);
  await game(-900, 0); ann.emit('xel:counter:new', PISTOL);
  await ann.told(/as many guns of that kind as you can\. The \$900 paid/, at); await until('it leaves the locker', () => drops(at).includes(PISTOL), 5000);
  await s.line(/\[staff\] gun shop: .*as many guns of that kind on them as they may have/, 3000, line);
  if (await count('pistol') !== 1) throw new Error('one more pistol');
  await s.run('t_most off', /most set/);
  // Said, and never paid: nothing.
  at = ann.events.length;
  ann.emit('xel:counter:new', 0x298d4e30); await until('it leaves the locker', () => drops(at).includes(0x298d4e30), 7000);
  if (await count('rifle_556')) throw new Error('a rifle for nothing');
  await has(cash - 2000, bank - 450, 'nothing paid, nothing back');
  // Something else was paid there, such as a vest: no gun, no money back.
  await game(-300, 0); await sleep(1500); await has(cash - 2300, bank - 450, 'the vest');
  at = ann.events.length;
  ann.move(was ?? [0, 0, 10]); await until('gone', () => told(at).at(-1)?.[0] === false, 4000);
  if (Object.keys(told(at).at(-1)[3]).length) throw new Error('prices away from the shop');
  ann.emit('xel:counter:new', WCR1); await sleep(300);
  for (const name of ['pistol', 'revolver_wcr1', 'pistol_1922']) await s.run(`t_clear ${ann.id} ${name}`, /cleared/);
  await s.run(`removemoney ${ann.id} cash ${ann.data.money.cash - cash + 5000}`, /cash/); await s.run(`removemoney ${ann.id} bank ${ann.data.money.bank - bank + 5000}`, /bank/);
});

// Before they pay: what they couldn't keep isn't offered, and they read why, once.
await test('at a gun shop: one gun too many of a kind, or no room for it, is not offered', async () => {
  const told = (from = 0) => ann.events.slice(from).filter(e => e.name === 'xel:counter').map(e => e.args);
  const run = (line, re) => s.run(line, re), was = ann.at;
  const PISTOL = '362c337e', WCR1 = '40c2bfb8', M1922 = '63701876', SHOTGUN = shelves.match(/name = "(shotgun_\w+)"/)[1];
  const hash = name => new RegExp(`"${name}", "[^"]*", "([0-9a-f]{8})"`).exec(readFileSync(new URL('../resources/xel_core/config/guns.luau', import.meta.url), 'utf8'))[1];
  let from = ann.events.length;
  const off = gun => told(from).at(-1)?.[1].includes(gun);
  const shows = (what, ...guns) => until(what, () => told(from).length && guns.every(g => !off(g)), 4000);
  const hides = (what, ...guns) => until(what, () => told(from).length && guns.every(g => off(g)), 4000);
  const said = (re, at = from) => ann.events.slice(at).filter(e => re.test(JSON.stringify(e.args ?? ''))).length;
  const HANDGUNS = /as many handguns as you can \(2\)/, ROOM = /no room on you for some of the guns/;
  await run('t_most on', /most set/); await run(`t_give ${ann.id} pistol`, /given\s+true/); await run(`t_give ${ann.id} revolver_wcr1`, /given\s+true/);
  // From the street, 20 metres away: nothing is offered already, and nothing said yet.
  ann.move([-737.3, 653.1, 3.1]); await hides('a third handgun hidden', M1922);
  if (off(PISTOL) || off(WCR1)) throw new Error('the guns they have are hidden: no rounds or parts for them');
  // Their game alone knows whether its shop shows those as owned: it is told that a second one couldn't be kept.
  if (![PISTOL, WCR1].every(g => told(from).at(-1)[4].includes(g)) || told(from).at(-1)[4].includes(M1922)) throw new Error(`not twice: ${told(from).at(-1)[4]}`);
  if (M1922 in told(from).at(-1)[3]) throw new Error('a price for what is hidden');
  if (told(from).at(-1)[3]['3ca840bd'] !== 2800) throw new Error('a page that is open would show another price than ours');
  if (off(hash(SHOTGUN))) throw new Error('a long gun is hidden: they carry none');
  await sleep(1500); if (said(HANDGUNS)) throw new Error('said to somebody walking past');
  ann.move([-755.8, 654.9, 3.6]); await until('why', () => said(HANDGUNS) === 1, 3000);
  const still = told(from).length; await sleep(3000);
  if (told(from).length !== still || said(HANDGUNS) !== 1) throw new Error('told again while nothing changes');
  // One goes: another can be bought, and the one that went as well. It comes back: not offered again, and not said twice.
  await run(`t_clear ${ann.id} revolver_wcr1`, /cleared/); await shows('two to choose from', M1922, WCR1);
  if (told(from).at(-1)[4].length) throw new Error('a second pistol would fit');
  if (told(from).at(-1)[2].includes(WCR1)) throw new Error('the revolver is still theirs');
  await run(`t_give ${ann.id} revolver_wcr1`, /given\s+true/); await hides('full again', M1922);
  // In the bag it isn't on them (`weapons.most`): the same.
  await run(`t_give ${ann.id} duffelbag`, /given\s+true/); await run(`t_bag ${ann.id} revolver_wcr1`, /bagged\s+true/);
  await shows('one in the bag', M1922, WCR1);
  await sleep(1200); if (said(HANDGUNS) !== 1) throw new Error('said twice in one visit');
  // One handgun on them, and one new in the locker: a third isn't offered while the server looks at it. Never paid: offered again.
  let at = ann.events.length;
  ann.emit('xel:counter:new', parseInt(WCR1, 16));
  await until('the next one hidden at once', () => told(at).at(-1)?.[1].includes(M1922), 900);
  if (told(at).at(-1)[1].includes(WCR1)) throw new Error('the gun just bought vanishes from the counter');
  await until('dropped', () => ann.events.slice(at).some(e => e.name === 'xel:counter:drop'), 7000); await shows('not bought after all', M1922, WCR1);
  // Paid: theirs, and full.
  await run(`addmoney ${ann.id} cash 1700`, /cash/); at = ann.events.length;
  await game(-1700, 0); ann.emit('xel:counter:new', parseInt(WCR1, 16));
  await ann.told(/WCR1 revolver: in your pockets, for \$1,700/, at); await hides('full', M1922);
  // No limit, but no room.
  await run('t_most off', /most set/); await shows('no limit', M1922);
  await run('t_room 2', /room set/); await hides('no room', M1922, hash(SHOTGUN)); await until('why', () => said(ROOM) === 1, 3000);
  await run(`t_clear ${ann.id} revolver_wcr1`, /cleared/); await shows('room for one', M1922, hash(SHOTGUN));
  await run('t_room 12', /room set/); await run(`t_clear ${ann.id} pistol`, /cleared/); await run(`t_clear ${ann.id} duffelbag`, /cleared/);
  from = ann.events.length; ann.move(was ?? [0, 0, 10]); await until('gone', () => told(from).at(-1)?.[0] === false, 4000);
});

// Killed by one of its people, or arrested, the game takes all the cash and $15,000 of the bank, and its report is like a purchase's.
const says = (what, cash, bank) => ann.emit(`xel:bill:${what}`, cash, bank);
const die = async () => { ann.order({ do: 'died' }); await until('down', () => ann.data.metadata.isDead === true); await sleep(150); };
const up = async () => { await s.run(`revive ${ann.id}`); await until('up', () => ann.data.metadata.isDead === false); ann.order({ do: 'respawned' }); await sleep(700); };
const rich = async () => { await s.run(`setmoney ${ann.id} cash 4000`, /cash/); await s.run(`setmoney ${ann.id} bank 20000`, /bank/); await has(4000, 20000, 'the money'); };
const quiet = () => sleep(1300); // no report of theirs just before

await test('what the game takes for a death is put back, and what is bought before and after is paid', async () => {
  await rich(); await game(-50, 0); await has(3950, 20000, 'just before');
  await quiet(); await die();
  await game(0, -1700); await has(3950, 18300, 'bought as they fell, told a moment later');
  await quiet(); says('fell', 3950, 18300);
  const back = await game(-3950, -15000);
  if (back.cash !== 3950 || back.bank !== 18300) throw new Error(JSON.stringify(back));
  says('back', 0, 3300); await sleep(300); await has(3950, 18300, 'nothing taken');
  await up(); await game(-20, -300); await has(3930, 18000, 'bought as soon as they are up');
});

await test('a purchase told together with the bill is paid, the rest put back', async () => {
  await rich(); await quiet(); await game(-50, 0); await die(); // the next one waits half a second in their game
  says('fell', 3886, 20000); await game(-3950, -15000); await has(3886, 20000, 'the $64 they had just spent');
  await game(-10, 0); await has(3886, 20000, 'still on the ground');
  says('back', 0, 5000); await up(); await game(-100, 0); await has(3786, 20000, 'on their feet');
});

await test('the bill told after the life came back: that much and no more', async () => {
  await rich(); await quiet(); await die(); says('fell', 4000, 20000); await sleep(200); says('back', 0, 5000);
  await game(-4000, -15900); await has(4000, 19100, '$900 more than the bill');
  await game(-100, 0); await has(3900, 19100, 'the bill counts once'); await up();
});

await test('dying without a bill refunds nothing, nor does saying so without dying', async () => {
  await rich(); await quiet(); await die(); says('fell', 4000, 20000); await sleep(200); says('back', 4000, 20000);
  await sleep(200); await up(); await game(-300, 0); await has(3700, 20000, 'bought at once');
  await quiet(); says('fell', 3700, 20000); await game(-200, 0); says('back', 0, 0); await game(-100, 0); await has(3400, 20000, 'nobody died');
  for (const bad of [[-5, 1], ['a', {}], [null], [1e12, 1e12]]) { says('fell', ...bad); says('back', ...bad); }
});

await test('a game that says nothing of it: known by its moment', async () => {
  await rich(); await quiet(); await die(); await game(-30, 0); await has(3970, 20000, 'just bought');
  await sleep(900); await game(-3970, -15000); await has(3970, 20000, 'the bill');
  await up(); await sleep(1500); await game(-70, 0); await has(3900, 20000, 'later');
});

await test('an arrest costs nothing either', async () => {
  await rich(); await quiet(); await s.run(`t_busted ${ann.id}`, /busted/); await game(-40, 0); await has(3960, 20000, 'just before');
  await quiet(); says('fell', 3960, 20000); await game(-3960, -15000); await has(3960, 20000, 'the bill');
  says('back', 3960, 20000); await sleep(200); await game(-60, 0); await has(3900, 20000, 'afterwards');
});

await test('giving up costs death.fee and nothing else; with death.enabled = false, nothing at all', async () => {
  await s.run('t_death on 1', /death set/); await rich(); await quiet(); await die();
  says('fell', 4000, 20000); await game(-4000, -15000); says('back', 0, 5000); await sleep(1200);
  ann.emit('xel:respawn'); await until('up', () => ann.data.metadata.isDead === false); ann.order({ do: 'respawned' }); await has(4000, 19500, 'the fee');
  await sleep(700); await s.run('t_death off 180', /death set/); await rich(); await quiet();
  ann.order({ do: 'died' }); await sleep(700); says('fell', 4000, 20000); await sleep(300); ann.order({ do: 'respawned' });
  await game(-4000, -15000); await has(4000, 20000, 'no bill'); says('back', 4000, 20000);
  await sleep(200); await game(-25, 0); await has(3975, 20000, 'a purchase'); if (ann.data.metadata.isDead) throw new Error('down');
  await s.run('t_death on 180', /death set/);
  await s.run(`setmoney ${ann.id} cash 300`, /cash/); await s.run(`setmoney ${ann.id} bank 0`, /bank/); await has(300, 0, 'as before');
});

await test('nonsense changes nothing', async () => {
  await sleep(10100); // the count of reports starts again
  for (const [cash, bank] of [[-1.5, 0], ['-5', 0], [null, -5], [{}, []], [-2e9, 0], [0, 0]]) await game(cash, bank, { a: 1 });
  await has(300, 0, 'the same money');
});

await test('a flood is dropped, not booked', async () => {
  await sleep(10100);
  for (let i = 0; i < 60; i++) ann.emit('wallet:game', -1, 0, 'Game');
  await sleep(1000);
  await has(270, 0, 'thirty of the sixty');
});

await test('the journal says what it was, in our words', async () => {
  const { all, close } = await s.disk();
  const reasons = new Set(all(`SELECT DISTINCT reason FROM xel_transactions WHERE source = 'game'`).map(r => r.reason));
  close();
  if ([...reasons].sort().join() !== 'the game: ATM,the game: petrol,the game: shop') throw new Error([...reasons].join());
});

await test('no script error', async () => { if (s.errors().length) throw new Error(s.errors().join('\n')); });

await s.remove();
finish();
