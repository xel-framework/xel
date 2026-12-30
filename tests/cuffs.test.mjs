/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// /cuff, /putin and /takeout of xel_jobs where the platform handcuffs and seats people from the server (`cuff`, `seat_put`,
// `seat_leave`): the server asks the platform, never the script in their game as well.
// `node tests/cuffs.test.mjs [part of a name]`
import { Server, test, finish, until, sleep } from './harness.mjs';

// A platform that has them: a stand-in with their answers, which keeps who is in handcuffs and tells a player's game of a seat
// as `t_seat`. A second resource's handcuffs are `t_other`. On a server that has `cuff` itself, that one is asked instead.
const PLATFORM = `
if type(cuff) ~= "function" then
	local by, out = {}, {}
	local function change(owner, id, on_)
		if not player(id) then return false, "no such player" end
		if by[id] and by[id] ~= owner then return false, "cuffed by another resource" end
		if (by[id] ~= nil) == on_ then return false end
		by[id] = on_ and owner or nil
		set_timeout(0, function() emit("player_cuffed", id, on_) end)
		return true
	end
	cuff = function(id, on_) return change("us", id, on_) end
	cuffed = function(id) return by[id] ~= nil end
	register_command("t_other", function(_, w) change("other", tonumber(w[1]), w[2] == "1") end)
end
on("player_cuffed", function(id, on_) print(\`t_cuff {id} {on_}\`) end)
seat_put = function(id, object, n)
	if n and (n < -1 or n > 14) then error("seat_put: seat is -1 (the driver) or 0 to 14") end
	if not player(id) then return false, "no such player" end
	net.emit(id, "t_seat", object, n)
	return true
end
seat_leave = function(id)
	if not player(id) then return false, "no such player" end
	net.emit(id, "t_seat", "leave")
	return true
end
register_command("t_mark", function(_, w) XEL.thread(function() XEL.getPlayer(tonumber(w[1])):setMeta("cuffed", w[2] == "1" and true or w[2] == "rope" and "rope" or false) end) end)
register_command("t_who", function() local list = {} for _, p in players() do if cuffed(p.id) then table.insert(list, p.id) end end print("t_who [" .. table.concat(list, " ") .. "]") end)
`;
const s = await new Server({
  ours: ['xel_core', 'xel_jobs'],
  config: 'Config.debug = true\nConfig.death.seconds = 60',
  files: {
    'xel_jobs/config.luau': t => PLATFORM + t + '\nConfig.seat.ms, Config.seat.seconds, Config.cuffs.ms = 300, 6, 0\nConfig.seatOrder = { 1, 2 }\n',
    'xel_core/server/stock.luau': t => t + '\nif type(cuff) == "function" then register_command("t_other", function(_, w) cuff(tonumber(w[1]), w[2] == "1") end) end\n',
    'xel_jobs/seats.luau': t => t + '\nregister_command("testcar", function(src) spawn_car(src, "3d45e1e69ec09232", { handoff = true, at = { player(src).pos.x, player(src).pos.y, player(src).pos.z } }) end)\n',
  },
}).start();
// What the platform told a player's game of seats, once it is that.
const seats = async (p, wanted, what) => { await until(what, () => JSON.stringify(p.seats) === JSON.stringify(wanted), 3000).catch(() => same(p.seats, wanted, what)); };
const same = (a, b, what) => { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`${what}: ${JSON.stringify(a)} instead of ${JSON.stringify(b)}`); };
const MODEL = '3d45e1e69ec09232';
const play = async (name, at) => {
  const p = await s.join(name, at);
  await p.hello();
  await p.create(name[0].toUpperCase() + name.slice(1), 'Dale');
  // `has`: the seats its vehicle has, where the game puts it when the platform is asked.
  p.has = [0, 1, 2]; p.seats = []; p.asked = [];
  const take = p.take.bind(p);
  p.take = e => {
    take(e);
    if (e.name === 't_seat') {
      const [object, n] = e.args;
      p.seats.push(object === 'leave' ? 'leave' : object == null ? 'forget' : n ?? 'any');
      if (object === 'leave') { if (!p.stuck) p.order({ do: 'seat', object: 0 }); else p.stuck--; }
      else if (object != null) {
        const seat = n ?? p.has[0];
        if (p.has.includes(seat)) p.order({ do: 'seat', object, seat, model: MODEL });
      }
    } else if (e.name === 'xel:ask:xel_jobs' && e.args[1].name === 'seats') {
      p.emit('xel:ui:result', e.args[0], true, p.says); // how many seats their platform sees in it, if it can
    } else if (/^xel_jobs:(putIn|takeOut)$/.test(e.name)) p.asked.push(e.name);
  };
  return p;
};
const act = async (p, line, told) => {
  const from = p.events.length;
  p.say(line);
  const b = await p.next('xel:ui:progress', () => true, 4000, from);
  await sleep(350);
  p.emit('xel:ui:result', b.args[0], true);
  return p.told(told, from).catch(e => { throw new Error(e.message + JSON.stringify(p.notices(from))); });
};
const says = async (p, line, told) => {
  const from = p.events.length;
  p.say(line);
  await p.told(told, from).catch(e => { throw new Error(e.message + JSON.stringify(p.notices(from))); });
};
// Who the platform has in handcuffs, once it is `ids`.
const inCuffs = async (...ids) => {
  let last;
  await until('t_who', async () => (last = (await s.run('t_who', /t_who \[(.*)\]/))[1]) === ids.join(' '), 4000).catch(() => { throw new Error(`in handcuffs: [${last}] instead of [${ids.join(' ')}]`); });
};

await s.line(/XEL .* ready/);
const cop = await play('cop', [0, 0, 10]), bob = await play('bob', [1, 0, 10]);
await s.run(`setjob ${cop.id} police 1`, /police/);
cop.say('/duty');
await until('duty', () => cop.data.job.onDuty);
await s.run(`giveitem ${cop.id} handcuffs 1`, /handcuffs/i);

await test('/cuff and /uncuff: the platform is asked by the server, and their game is told so', async () => {
  await inCuffs();
  await says(cop, `/cuff ${bob.id}`, /is in handcuffs/);
  await inCuffs(bob.id);
  const settings = bob.events.findLast(e => e.name === 'xel_jobs:cuffs').args[0];
  same([settings.server, settings.game], [true, true], 'what their game is told');
  await says(cop, `/uncuff ${bob.id}`, /is free/);
  await inCuffs();
});

await test('they follow the mark, whoever sets it, and another resource\'s handcuffs are left alone', async () => {
  await s.run(`t_mark ${bob.id} rope`); await inCuffs(bob.id);
  const mark = s.lines.length;
  await s.run(`t_mark ${bob.id} 1`); await until('handcuffs', () => bob.data.metadata.cuffed === true); await inCuffs(bob.id);
  same(s.lines.slice(mark).filter(l => /t_cuff \d/.test(l)), [], 'asked again for the same');
  await s.run(`t_mark ${bob.id} 0`); await inCuffs();
  await s.run(`t_other ${bob.id} 1`); await inCuffs(bob.id);
  await s.run(`t_mark ${bob.id} 1`); await s.line(/handcuffs: the platform didn't .*: cuffed by another resource/, 4000, mark);
  // That one lets go: ours are on.
  const from = s.lines.length;
  await s.run(`t_other ${bob.id} 0`);
  await s.line(new RegExp(`t_cuff ${bob.id} true`), 4000, from); await inCuffs(bob.id);
  await s.run(`t_mark ${bob.id} 0`); await inCuffs();
});

await test('put into a vehicle by the server: the back first, and nothing asked of their script', async () => {
  cop.say('/testcar');
  const car = await until('the car', () => [...cop.objects.values()].find(o => o.owner === cop.id));
  cop.order({ do: 'seat', object: car.id, seat: -1, model: car.model }); await sleep(1500);
  cop.order({ do: 'seat', object: 0 }); await sleep(1200);
  await says(cop, `/cuff ${bob.id}`, /is in handcuffs/);
  const mark = s.lines.length;
  await act(cop, `/putin ${bob.id}`, /Bob Dale is in the vehicle/);
  await seats(bob, [1, 'forget'], 'seats asked for');
  await s.line(new RegExp(`putin: #${bob.id} in seat 1$`), 2000, mark);
  await inCuffs(bob.id);
  // Out: asked again when their game wouldn't, then set down beside the officer.
  bob.seats = []; bob.stuck = 1;
  const from = bob.events.length;
  await act(cop, `/takeout ${bob.id}`, /Bob Dale is out of the vehicle/);
  await seats(bob, ['leave', 'leave'], 'asked to leave');
  const beside = await bob.next('xel_jobs:beside', () => true, 2000, from);
  same(beside.args, [cop.id], 'the officer');
  await sleep(1300);
  if (cop.notices().some(t => /got out/.test(t))) throw new Error('taken for an escape');
  same(bob.asked, [], 'asked of their script as well');
});

await test('a seat where a player sits is passed over; one the game doesn\'t take: the next, then any', async () => {
  const car = [...cop.objects.values()].find(o => o.owner === cop.id);
  cop.order({ do: 'seat', object: car.id, seat: 1, model: car.model }); await sleep(1500);
  bob.seats = [];
  await act(cop, `/putin ${bob.id}`, /Bob Dale is in the vehicle/);
  await seats(bob, [2, 'forget'], 'seats asked for with the officer in the back');
  await act(cop, `/takeout ${bob.id}`, /Bob Dale is out/);
  cop.order({ do: 'seat', object: 0 }); await sleep(1200);
  bob.seats = []; bob.has = [2];
  await act(cop, `/putin ${bob.id}`, /Bob Dale is in the vehicle/);
  await seats(bob, [1, 2, 'forget'], 'seats asked for in a vehicle without the first');
  await act(cop, `/takeout ${bob.id}`, /Bob Dale is out/);
  bob.seats = []; bob.has = [0];
  await act(cop, `/putin ${bob.id}`, /Bob Dale is in the vehicle/);
  await seats(bob, [1, 2, 'any', 'forget'], 'seats asked for in a vehicle without a back');
  await act(cop, `/takeout ${bob.id}`, /Bob Dale is out/);
});

await test('where their game can tell the seats: only those, and none outside', async () => {
  bob.says = 1; bob.has = [0, 1, 2]; bob.seats = [];
  await act(cop, `/putin ${bob.id}`, /Bob Dale is in the vehicle/);
  await seats(bob, [0, 'forget'], 'a two-seater');
  await act(cop, `/takeout ${bob.id}`, /Bob Dale is out/);
  bob.says = 3; bob.seats = [];
  await act(cop, `/putin ${bob.id}`, /Bob Dale is in the vehicle/);
  await seats(bob, [1, 'forget'], 'with a back bench');
  await act(cop, `/takeout ${bob.id}`, /Bob Dale is out/);
  bob.says = 1; bob.has = []; bob.seats = [];
  await act(cop, `/putin ${bob.id}`, /couldn't get in/);
  await seats(bob, [0, 'forget'], 'and not "any" after the last');
  for (const odd of ['1', 0, 99, {}, 'x']) {
    bob.says = odd; bob.has = [1]; bob.seats = [];
    await act(cop, `/putin ${bob.id}`, /Bob Dale is in the vehicle|couldn't get in/);
    if (odd !== '1') { same(bob.seats[0], 1, `answered ${JSON.stringify(odd)}`); await act(cop, `/takeout ${bob.id}`, /Bob Dale is out/); }
  }
  bob.says = undefined;
});

await test('no free seat, and a game that never gets them in: said, and the platform is told to forget it', async () => {
  const car = [...cop.objects.values()].find(o => o.owner === cop.id);
  bob.seats = []; bob.has = [];
  await act(cop, `/putin ${bob.id}`, /couldn't get in/);
  await seats(bob, [1, 2, 'any', 'forget'], 'seats asked for');
  const eve = await play('eve', [1, 1, 10]);
  cop.order({ do: 'seat', object: car.id, seat: 1, model: car.model }); eve.order({ do: 'seat', object: car.id, seat: 2, model: car.model });
  await sleep(1500);
  bob.seats = [];
  await act(cop, `/putin ${bob.id}`, /No free seat/);
  same(bob.seats, [], 'asked though it is full');
  await eve.leave();
  cop.order({ do: 'seat', object: 0 }); await sleep(1200);
  bob.has = [0, 1, 2];
  same(bob.asked, [], 'asked of their script as well');
});

await test('back on after a restart of the script, and with whoever comes back in handcuffs', async () => {
  await inCuffs(bob.id);
  const mark = s.lines.length;
  s.process.stdin.write('restart xel_jobs\n');
  await s.line(new RegExp(`t_cuff ${bob.id} true`), 8000, mark);
  await inCuffs(bob.id);
  // Gone, and back with the same character: the mark was saved.
  await bob.leave();
  await inCuffs();
  const back = await s.join('bob', [1, 0, 10]);
  await back.hello();
  if (!back.data) await back.select();
  await inCuffs(back.id);
});

await test('no script error', async () => { if (s.errors().length) throw new Error(s.errors().join('\n      ')); });

await s.remove();
finish();
