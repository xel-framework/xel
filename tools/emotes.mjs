/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Writes the list of gestures of docs/addons/xel_emotes-list.md from resources/xel_emotes. `--check`: only says if it is old.
import { readFileSync, writeFileSync, existsSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const read = f => readFileSync(join(root, f), 'utf8').replaceAll('\r\n', '\n');
const source = read('resources/xel_emotes/emotes.luau'), config = read('resources/xel_emotes/config.luau');

const emotes = [...source.matchAll(/^\t\{ "([a-z0-9_]+)", "([a-z]+)(\/[a-z]+)?", "[^"]+", "([^"]*)"(?:, "([mf]?)")?(?:, (\d+))? \},$/gm)]
  .map(([, name, group, part, words, sex]) => ({ name, group, part: group + (part ?? ''), words, sex }));
const part = (text, lang) => new RegExp(`^\\t${lang} = \\{\\n([\\s\\S]*?)^\\t\\},`, 'm').exec(text)[1];
const pairs = text => Object.fromEntries([...text.matchAll(/^\t+\[?"?([\w@/]+)"?\]? = "((?:[^"\\]|\\.)*)",$/gm)].map(([, k, v]) => [k, v.replace(/\\(.)/g, '$1')]));
const words = source.slice(source.indexOf('EmoteWords = {'));
const dictionary = { en: pairs(part(words, 'en')), fr: pairs(part(words, 'fr')) };
const texts = { en: pairs(part(config, 'en')), fr: pairs(part(config, 'fr')) };

// As label() of server.luau makes it.
const label = (e, lang) => {
  const list = e.words.split(/\s+/).filter(Boolean).map(w => dictionary[lang][w] ?? dictionary.en[w] ?? w);
  const number = /_(\d+)$/.exec(e.name);
  const s = (list.length ? list.join(', ') : texts[lang].plain) + (number ? ` ${number[1]}` : '');
  return s[0].toUpperCase() + s.slice(1);
};

const groups = [...new Set(emotes.map(e => e.group))];
const parts = g => [...new Set(emotes.filter(e => e.group === g).map(e => e.part))].sort((a, b) => a.endsWith('/other') - b.endsWith('/other'));
const anchor = g => texts.en[g].toLowerCase().replace(/[^a-z0-9]+/g, '-');
const table = list => `
| Command | In the menu | In French | |
|---|---|---|---|
${list.map(e => `| \`/e ${e.name}\` | ${label(e, 'en')} | ${label(e, 'fr')} | ${e.sex ? e.sex.toUpperCase() : ''} |`).join('\n')}
`;
for (const key of new Set(emotes.flatMap(e => [e.group, e.part]))) for (const lang of ['en', 'fr'])
  if (!texts[lang][key]) { console.error(`config.luau has no ${lang} text for ${key}`); process.exit(1); }
const file = 'docs/addons/xel_emotes-list.md';
const page = `# The ${emotes.length} gestures

Every gesture of [\`xel_emotes\`](xel_emotes.md), by the groups of its menu. Type the command in the chat, or pick the label in
\`/emotes\`. Walking ends one, and so does \`/e stop\`.

The game has some of them for men or for women only: **M** or **F**. Everyone can play them all. A name that ends with
\`_a\` or \`_b\` is one half of something two people do, each facing the other. \`_2\`, \`_3\`: another way of the same.

::: warning
They were read in the game: see [all its animations](https://xel-anims.37-27-148-191.sslip.io/). Some 390 were tried in the game.
:::

| Group | In French | How many |
|---|---|---|
${groups.map(g => `| [${texts.en[g]}](#${anchor(g)}) | ${texts.fr[g]} | ${emotes.filter(e => e.group === g).length} |`).join('\n')}
${groups.map(g => `
## ${texts.en[g]}
${parts(g).map(p => `${p === g ? '' : `
### ${texts.en[g]}: ${texts.en[p]}

In French: ${texts.fr[p]}. ${emotes.filter(e => e.part === p).length} of them.
`}${table(emotes.filter(e => e.part === p))}`).join('')}`).join('')}
<!-- Made by tools/emotes.mjs: change resources/xel_emotes/emotes.luau, then run it. -->
`;
const total = (source.slice(0, source.indexOf('EmoteWords = {')).match(/^\t\{ "/gm) || []).length;
if (total !== emotes.length) { console.error(`${total} rows in emotes.luau, ${emotes.length} understood`); process.exit(1); }
if (process.argv.includes('--check')) {
  const same = existsSync(join(root, file)) && read(file) === page;
  console.log(same ? 'the list of gestures is up to date' : 'the list of gestures is old\nRun: node tools/emotes.mjs');
  process.exit(same ? 0 : 1);
}
writeFileSync(join(root, file), page);
console.log(`${emotes.length} gestures written to ${file}`);
