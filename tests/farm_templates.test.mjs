/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_farm: its templates, placed and worked as staff and players would. The other half: farm_templates_more.test.mjs.
// `node tests/farm_templates.test.mjs [part of a name]`
import { test, finish, until } from './harness.mjs';
import { s, same, play, templates, TEMPLATES } from './farm.mjs';

const ann = await play('ann');
await s.run(`setgroup ${ann.id} admin`, /group admin/);

await test('every template of the menu is placed and worked by one of the two suites', async () => {
  ann.say('/farm');
  await ann.choose('^New job');
  const menu = await until('the templates', () => ann.ui.kind === 'menu' && ann.ui.def.items.some(i => /^From nothing/.test(i.label)) && ann.ui);
  same(menu.def.items.map(i => i.label).filter(l => !/^(From nothing|Paste a job)/.test(l)).sort(), TEMPLATES.flat().sort(), 'the templates');
  await ann.shut();
});

await templates(ann, TEMPLATES[0]);

await test('nothing went wrong on the way', async () => {
  const wrong = s.lines.filter(l => /owed:|can't be read|not saved|not given back/.test(l));
  if (wrong.length || s.errors().length) throw new Error([...wrong, ...s.errors()].join('\n'));
});

await s.remove();
finish();
