/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_farm: the templates that farm_templates.test.mjs leaves. `node tests/farm_templates_more.test.mjs [part of a name]`
import { test, finish } from './harness.mjs';
import { s, play, templates, TEMPLATES } from './farm.mjs';

const ann = await play('ann');
await s.run(`setgroup ${ann.id} admin`, /group admin/);

await templates(ann, TEMPLATES[1]);

await test('nothing went wrong on the way', async () => {
  const wrong = s.lines.filter(l => /owed:|can't be read|not saved|not given back/.test(l));
  if (wrong.length || s.errors().length) throw new Error([...wrong, ...s.errors()].join('\n'));
});

await s.remove();
finish();
