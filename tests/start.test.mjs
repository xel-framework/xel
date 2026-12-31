/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The computer stands still for a moment while the server starts: the platform stops whatever was running, and the
// server must have its core all the same.
import { Server, test, finish, sleep } from './harness.mjs';

// Busy past the platform's limit, the first `times` times it is reached, copies of the resource before a restart included.
const stall = (times = 1) => `do
	local n = store.get("stall") or 0
	if n < ${times} then
		store.set("stall", n + 1)
		print("stalled here")
		local till = now() + 1.5
		while now() < till do end
	end
end\n`;
const before = (text, times) => source => {
  if (!source.includes(text)) throw new Error('not there any more: ' + text);
  return source.replace(text, () => stall(times) + text);
};
const quick = source => source.replace('PATIENCE = 30', 'PATIENCE = 5');
const MAIN = 'xel_core/server/main.luau', WATCH = 'xel_loading/server.luau';

async function stalled(files, ours = ['xel_core', 'xel_loading']) {
  const t = new Server({ ours, files: { ...(ours.includes('xel_loading') ? { [WATCH]: quick } : {}), ...files } });
  await t.start();
  await t.line(/stalled here/);
  return t;
}
async function getsIn(t) {
  await t.line(/XEL \S+ ready/, 25000);
  const a = await t.join('ann');
  await a.hello();
  await a.create('Ann', 'Lee');
}

for (const [where, files, ours] of [
  ['as its files load', { 'xel_core/server/util.luau': source => stall() + source }],
  ['in what runs as it starts, without xel_loading', { [MAIN]: before('Banner(Core.version') }, ['xel_core']],
  ['as it begins', { [MAIN]: before('Core.registry.load()') }],
  ['between two reads', { [MAIN]: before('Core.drops.load()') }],
  ['with a read on its way', { 'xel_core/server/db.luau': before('table.remove(reads, 1).run()') }],
  ['just before the end', { [MAIN]: before('Core.vehicles.putBack()') }],
]) {
  await test(`a stall ${where}: players get in`, async () => {
    const t = await stalled(files, ours);
    try {
      await getsIn(t);
      if (!ours) await t.line(/xel_core (didn't start|isn't running): starting it again \(1 of 3\)/, 15000);
    } finally {
      await t.remove();
    }
  });
}

await test('a core that can never start is tried three times, and the console says so', async () => {
  const t = await stalled({ 'xel_core/server/util.luau': source => stall(99) + source });
  try {
    await t.line(/again \(3 of 3\)/, 25000);
    await t.line(/xel_core still doesn't start/, 12000);
    await sleep(6000);
    const tries = t.lines.filter(l => /starting it again/.test(l)).length;
    if (tries !== 3) throw new Error(`${tries} tries`);
  } finally {
    await t.remove();
  }
});

await test('a core without its database, or stopped by its owner, is left alone', async () => {
  const t = new Server({ ours: ['xel_core', 'xel_loading'], files: { [WATCH]: quick, [MAIN]: source => source.replace('not Core.migrate()', 'true') } });
  try {
    await t.start();
    await t.line(/can't run without its database/);
    await sleep(11000);
    await t.run('restart xel_core', /xel_core \S+ restarted/);
    await t.run('stop xel_core', /xel_core stopped/);
    await sleep(6000);
    if (t.lines.some(l => /starting it again/.test(l))) throw new Error('it was started again');
  } finally {
    await t.remove();
  }
});

finish();
