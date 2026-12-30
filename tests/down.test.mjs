/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Someone down: kept there by the platform, so that the game lets others carry them, and in the way of before (`down`
// missing: a platform build older than that). `node tests/down.test.mjs`
import { Server, test, finish, until, sleep } from './harness.mjs';

const PROBE = `
if register_command then
	register_command("t_is", function(_, w)
		local to, mode = attached_to(tonumber(w[1]))
		print("t_is:", is_down(tonumber(w[1])), to or "-", mode or "-")
	end)
	register_command("t_cuff", function(_, w) Core.characters.setMeta(Core.sessions[tonumber(w[1])].character, "cuffed", true) print("t_cuff: done") end)
	register_command("t_out", function(_, w) XEL.thread(function() Core.sessionsApi.logout(tonumber(w[1])) print("t_out: done") end) end)
end
`;
const config = 'Config.paycheck.minutes = 0\nConfig.death.seconds = 3\n' + PROBE;
const boot = async (more = '') => {
  const s = await new Server({ ours: ['xel_core'], config: config + more }).start();
  await s.line(/XEL .* ready/);
  s.is = async p => (await s.run(`t_is ${p.id}`, /t_is: (.*)$/))[1].trim().split(/\s+/);
  s.play = async (name, at) => { const p = await s.join(name, at); await p.hello(); return p.create(name[0].toUpperCase() + name.slice(1), 'Dale'); };
  return s;
};
const same = (a, b, what) => { if (String(a) !== String(b)) throw new Error(`${what}: ${a} instead of ${b}`); };
const die = async p => { p.order({ do: 'died', weapon: '362c337e' }); await until(p.name + ' down', () => p.data.metadata.isDead === true); };
const carry = (p, whom) => p.order({ do: 'carry', player: whom ? whom.id : null });

const s = await boot();
const bob = await s.play('bob', [0, 0, 10]), ann = await s.play('ann', [1, 0, 10]);
const carried = by => until('carried by ' + by.name, async () => (await s.is(bob)).slice(1).join() === `${by.id},native`, 4000);
const free = () => until('carried by nobody', async () => (await s.is(bob))[1] === '-', 4000);

await test('down: the platform keeps them there, and nothing lifts them', async () => {
  same((await s.is(bob))[0], false, 'before');
  const from = bob.events.length;
  await die(bob);
  const [d] = (await bob.next('xel:client:death', a => a[0].visible, 3000, from)).args;
  same(d.native, true, 'their game knows'); same((await s.is(bob))[0], true, 'down for everyone');
  await sleep(1500);
  if (bob.events.slice(from).some(e => e.name === 'xel:body:lift')) throw new Error('lifted');
  same(bob.data.metadata.isDead, true, 'still down');
});

await test('someone picks them up and walks off: still down, wherever they are put', async () => {
  carry(ann, bob); await carried(ann);
  for (const x of [3, 5, 7]) { ann.move([x, 0, 10]); bob.move([x, 0, 10]); await sleep(300); }
  same((await s.is(bob)).join(), `true,${ann.id},native`, 'on her shoulders');
  carry(ann); await free();
  same(bob.data.metadata.isDead, true, 'put down'); same((await s.is(bob))[0], true, 'down');
});

await test('/revive: on their feet, and nobody can carry them', async () => {
  const from = bob.events.length;
  await s.run(`revive ${bob.id}`); await until('bob up', () => bob.data.metadata.isDead === false);
  await bob.next('xel:body:revive', () => true, 3000, from);
  same((await s.is(bob))[0], false, 'let up');
  bob.order({ do: 'respawned' }); await sleep(300);
  carry(ann, bob); await sleep(700); same((await s.is(bob))[1], '-', 'someone on their feet'); carry(ann);
});

await test('giving up while carried: the hospital, out of their arms', async () => {
  await sleep(1000); await die(bob);
  await sleep(10500); // the platform's own pause before the same two may do it again
  carry(ann, bob); await carried(ann);
  bob.emit('xel:respawn'); await until('bob up', () => bob.data.metadata.isDead === false); await free();
  carry(ann); bob.order({ do: 'respawned' }); await sleep(300);
});

await test('someone in handcuffs carries nobody', async () => {
  const cat = await s.play('cat', [8, 0, 10]);
  await s.run(`t_cuff ${cat.id}`, /t_cuff: done/);
  await until('cuffed', () => cat.data.metadata.cuffed === true);
  bob.move([8, 0.5, 10]); await sleep(300); await die(bob);
  carry(cat, bob); await sleep(1500); same((await s.is(bob))[1], '-', 'in cuffed hands');
  carry(cat); await cat.leave();
});

await test('leaving while down, and the list of characters: the next one stands', async () => {
  same((await s.is(bob))[0], true, 'down');
  await s.run(`t_out ${bob.id}`, /t_out: done/); await until('at the list', () => !bob.data && bob.characters);
  await until('let up', async () => (await s.is(bob))[0] === 'false', 3000);
  await bob.select(0); await until('down again', () => bob.data.metadata.isDead === true);
  await until('down for everyone', async () => (await s.is(bob))[0] === 'true', 4000);
  await s.run(`revive ${bob.id}`); await until('bob up', () => bob.data.metadata.isDead === false);
  same((await s.is(bob))[0], false, 'let up');
});

await test('no script error', async () => { if (s.errors().length) throw new Error(s.errors().join('\n')); });
await s.remove();

const closed = await boot('Config.death.carry = false\n');
await test('`death.carry = false`: nobody is carried', async () => {
  const dan = await closed.play('dan', [0, 0, 10]), eve = await closed.play('eve', [1, 0, 10]);
  await die(dan); carry(eve, dan); await sleep(1500);
  same((await closed.is(dan)).slice(0, 2).join(), 'true,-', 'dan');
  if (closed.errors().length) throw new Error(closed.errors().join('\n'));
});
await closed.remove();

// A platform that can't keep someone down.
const old = await boot('down = false\n');
await test('before `down`: lifted where they fell, and the game\'s own hospital counts as a way up', async () => {
  const fay = await old.play('fay', [0, 0, 10]);
  let from = fay.events.length;
  await die(fay); await fay.next('xel:body:lift', () => true, 3000, from);
  same(fay.events.slice(from).find(e => e.name === 'xel:client:death').args[0].native, false, 'native');
  await sleep(2200); same(fay.data.metadata.isDead, true, 'up by themselves');
  from = fay.events.length;
  fay.order({ do: 'died', weapon: '362c337e' }); // hurt again on the ground
  await fay.next('xel:body:lift', () => true, 3000, from);
  if (fay.events.slice(from).some(e => e.name === 'xel:client:death')) throw new Error('the wait began again');
  await old.run(`revive ${fay.id}`); await until('fay up', () => fay.data.metadata.isDead === false);
  // The game was faster: it took them far away.
  const bank = fay.data.money.bank;
  await sleep(1200); await die(fay); fay.move([900, 0, 10]);
  await until('fay up again', () => fay.data.metadata.isDead === false, 6000);
  await until('the bill', () => fay.data.money.bank === bank - 500, 3000);
  if (old.errors().length) throw new Error(old.errors().join('\n'));
});
await old.remove();
finish();
