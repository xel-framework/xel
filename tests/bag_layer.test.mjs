/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Taking a bag on the interaction layer (XEL.registerAction, everyone = true): the game's targeting, and the actions menu where
// Config.interaction = "menus" leaves no prompt of its own. The prompt itself is in bag.test.mjs.
// `node tests/bag_layer.test.mjs [part of a name]`
import { Server, test, finish, until, sleep } from './harness.mjs';

const files = { 'xel_bag/config.luau': t => t.replace('helplessMs = 3000', 'helplessMs = 400').replace('snatchMs = 4000', 'snatchMs = 1200').replace('pause = 15', 'pause = 0.2').replace('spared = 60', 'spared = 1') };
const same = (a, b, what) => { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`${what}: ${JSON.stringify(a)} instead of ${JSON.stringify(b)}`); };
// A player whose game answers a bar by finishing it.
const wire = (p) => {
  const take = p.take.bind(p);
  p.take = e => {
    take(e);
    if (e.name === 'xel:ui:progress') setTimeout(() => p.emit('xel:ui:result', e.args[0], true), e.args[1].ms + 20);
  };
  return p;
};
const list = (box) => Object.values(box?.items ?? {});
const has = async (p) => {
  p.emit('xel:inv:close'); p.inventory = null; await sleep(350); p.emit('xel:inv:open');
  await until(`${p.name}'s pockets`, () => p.inventory?.player);
  return list(p.inventory.player).some(i => i.name === 'duffelbag');
};
const stand = (p, x, y, heading) => { p.move([x, y, 10]); p.order({ do: 'face', heading }); };
const offered = p => p.events.findLast(e => e.name === 'xel_bag:offer')?.args[0] || null;
// The key of the actions menu (F5), pressed until the menu is there (the server takes one press in half a second).
const menu = async (p) => {
  let at = 0;
  return (await until(`${p.name}'s menu`, () => {
    if (p.ui.kind === 'menu') return p.ui;
    if (!p.ui.kind && Date.now() - at > 700) { at = Date.now(); p.emit('xel:actions'); }
  })).def;
};

async function scenario(mode, run) {
  const s = await new Server({ ours: ['xel_core', 'xel_emotes', 'xel_bag'], config: `Config.debug = true\nConfig.interaction = "${mode}"`, files }).start();
  await s.line(/XEL .* ready/);
  const arrive = async (name, first, at) => { const p = wire(await s.join(name, at)); await p.hello(); await p.create(first, 'Moss'); return p; };
  const ann = await arrive('ann', 'Ann', [0, 0, 10]), bob = await arrive('bob', 'Bob', [50, 0, 10]);
  await s.run(`giveitem ${ann.id} duffelbag 1`, /duffelbag|Duffel/i);
  try { await run(s, ann, bob); } finally {
    await test(`${mode}: no script error in all of this`, async () => {
      const bad = s.lines.filter(l => /error:|stack|attempt to/i.test(l)); if (bad.length) throw new Error(bad.slice(0, 5).join('\n'));
    });
    await s.remove();
  }
}

await scenario('native', async (s, ann, bob) => {
  await test('native: the game is given the action, for everyone', async () => {
    const sent = await until('the actions', () => bob.events.filter(e => e.name === 'xel:client:actions').at(-1));
    const a = sent.args[0].find(x => x.id === 'xel_bag/take');
    if (!a) throw new Error('not sent: ' + sent.args[0].map(x => x.id));
    same([a.kind, a.everyone, a.label], ['player', true, 'Take the bag'], 'the action');
  });

  await test('native: a pick on someone with their hands up takes the bag; far away, or with no bag: nothing', async () => {
    stand(bob, 0, 0, 0); stand(ann, 0, 1, 0); await sleep(900);
    const at = { x: 0, y: 1, z: 10 };
    ann.say('/e handsup'); await sleep(500);
    // Far away, whatever their game says.
    stand(bob, 30, 0, 0); await sleep(900);
    bob.emit('xel:target', 'xel_bag/take', { kind: 'player', player: ann.id, ...at });
    await sleep(600);
    if (!(await has(ann))) throw new Error('taken from afar');
    stand(bob, 0, 0, 0); await sleep(900);
    let from = bob.events.length; const hers = ann.events.length;
    bob.emit('xel:target', 'xel_bag/take', { kind: 'player', player: ann.id, ...at });
    await bob.told(/You have the bag/, from); await ann.told(/Bob Moss took your bag/, hers);
    if (!(await has(bob)) || await has(ann)) throw new Error('not handed over');
    ann.emit('xel_emotes:ended');
    // Bob is the only one with a bag now: a pick on Ann has nothing to take.
    from = bob.events.length;
    bob.emit('xel:target', 'xel_bag/take', { kind: 'player', player: ann.id, ...at });
    await bob.told(/no bag to take here/, from);
    if (!(await has(bob))) throw new Error('lost it');
  });

  await test('native: the prompt is still there', async () => {
    stand(ann, 0, -1, 0); stand(bob, 0, 0, 0); await sleep(900);
    bob.say('/e handsup'); await until('offered to Ann', () => offered(ann) === 'Take the bag');
    bob.emit('xel_emotes:ended');
  });

  await test('native: a pick on someone who looks at them takes nothing, and they are told', async () => {
    // Bob carries the bag and looks north, to Ann.
    stand(bob, 0, 0, 0); stand(ann, 0, 1, 0); await sleep(900);
    const from = ann.events.length;
    ann.emit('xel:target', 'xel_bag/take', { kind: 'player', player: bob.id, x: 0, y: 0, z: 10 });
    await ann.told(/turned round/, from);
    if (!(await has(bob))) throw new Error('taken from who looks at them');
  });
});

await scenario('menus', async (s, ann, bob) => {
  // Ann carries the bag; Bob has none and has no job.
  await test('menus: no prompt is offered, and the key of the prompt does nothing', async () => {
    stand(bob, 0, 0, 0); stand(ann, 0, 1, 180); await sleep(900);
    ann.say('/e handsup'); await sleep(1500);
    if (offered(bob)) throw new Error('offered: ' + offered(bob));
    const from = bob.events.length;
    for (let i = 0; i < 3; i++) bob.emit('xel_bag:take');
    await sleep(800);
    same(bob.events.slice(from).filter(e => e.name === 'xel:ui:progress').length, 0, 'a bar');
    if (!(await has(ann))) throw new Error('taken though no one picked it');
  });

  await test('menus: the game gets no targeting list, and the actions menu has the line for someone without a job', async () => {
    if (bob.events.some(e => e.name === 'xel:client:actions')) throw new Error('a list of actions sent');
    const def = await menu(bob);
    same([def.title, def.items.map(i => i.label)], ['Actions', ['Give money', 'Take the bag']], 'the menu');
    await bob.shut();
    // Not in the job menu: someone without a job has none.
    bob.ui = {}; bob.emit('xel:jobmenu');
    await sleep(800);
    if (bob.ui.kind) throw new Error('a job menu all the same: ' + bob.ui.def?.title);
  });

  await test('menus: from someone with their hands up, chosen from the menu', async () => {
    await menu(bob);
    const from = bob.events.length, hers = ann.events.length;
    await bob.choose('Take the bag');
    await bob.told(/You have the bag/, from); await ann.told(/Bob Moss took your bag/, hers);
    if (!(await has(bob)) || await has(ann)) throw new Error('not handed over');
    ann.emit('xel_emotes:ended');
  });

  await test('menus: from behind it is the same, and they are warned', async () => {
    await sleep(1200); stand(bob, 0, 0, 0); stand(ann, 0, -1, 0); await sleep(900); // Ann behind him, both look north
    bob.ui = {}; ann.ui = {};
    await menu(ann);
    const from = ann.events.length, his = bob.events.length;
    await ann.choose('Take the bag');
    await bob.told(/pulling at your bag/, his, 6000);
    await ann.told(/You have the bag/, from, 6000);
    if (!(await has(ann)) || await has(bob)) throw new Error('not handed over');
  });

  await test('menus: with no bag near: told so, and nothing happens', async () => {
    await sleep(1200); stand(bob, 40, 0, 0); await sleep(900);
    bob.ui = {}; await menu(bob);
    const from = bob.events.length;
    await bob.choose('Take the bag');
    await bob.told(/no bag to take here/, from);
    if (!(await has(ann))) throw new Error('lost it');
  });
});

finish();
