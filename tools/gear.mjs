/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Writes resources/xel_character/gear.luau: the teeth, vests, belts, badges and bags of the character screen.
//   node tools/gear.mjs <folder> [--doubt] [--without teeth,grillz]
// The folder has two tables, tabs between, the names of the columns on the first line:
//   perso.tsv     every piece the game has: group part type sex style hash state donor in_xel
//                   style, state: "-" for none; donor: the model of the only one who has it, "-" when everybody does
//   gardees.tsv   those seen on somebody in the game: sex part type style hash state donor look
//                   look: "seen", "teeth" (behind closed lips, not judged) or "doubt" (nothing is seen of it: left out)
// Without gardees.tsv every piece of group 1 is taken, and the file says that nobody has tried them.
//   --doubt       takes those in doubt too      --without   leaves these parts out
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const args = process.argv.slice(2), folder = args.find((a, i) => !a.startsWith('--') && args[i - 1] !== '--without');
if (!folder) { console.error('Usage: node tools/gear.mjs <folder> [--doubt] [--without teeth,grillz]'); process.exit(2); }
const without = args.includes('--without') ? args[args.indexOf('--without') + 1].split(',') : [];

const PARTS = ['teeth', 'grillz', 'vest', 'belt', 'badge', 'bag'];
const NAMES = { armour: 'vest', belt: 'belt', badge: 'badge', bag: 'bag' };
// What the police wear: the setting `police` of xel_character. By type, and two whose type doesn't tell: a vest with POLICE written
// on it and a duty belt with handcuffs, seen in the pictures.
const POLICE = /^(badge|armortorso(law|swat)|beltattachmentpolice)/, POLICE_TOO = ['32e13df1', '1cd3b40f'];
const MOST = 40; // colours in one choice: a line of the street people's is searched backwards for who has it

const read = (name) => {
  const [head, ...lines] = readFileSync(join(folder, name), 'utf8').split(/\r?\n/).filter(Boolean).map((l) => l.split('\t'));
  return lines.map((l) => Object.fromEntries(head.map((h, i) => [h, l[i]])));
};
const all = read('perso.tsv').filter((r) => r.group === '1');
for (const r of all) r.part = NAMES[r.part] ?? (r.type === 'teethpresets' ? 'teeth' : 'grillz');
const tried = existsSync(join(folder, 'gardees.tsv'));
const taken = (tried ? read('gardees.tsv').filter((r) => r.look !== 'doubt' || args.includes('--doubt')) : all.filter((r) => r.in_xel === '0'))
  .filter((r) => !without.includes(r.part));
for (const r of taken) if (!/^[0-9a-f]{8}$/.test(r.hash) || !PARTS.includes(r.part) || !['m', 'f'].includes(r.sex)) { console.error('not a piece:', r); process.exit(1); }

// A choice is a style, with its colours; what has no style is one by itself.
function choices(rows) {
  const styles = new Map();
  for (const r of rows) {
    const key = r.style === '-' ? `${r.type} ~ ${r.hash}` : `${r.type} ${r.style}`;
    styles.set(key, [...(styles.get(key) ?? []), r]);
  }
  return [...styles].sort(([a], [b]) => (a < b ? -1 : 1)).flatMap(([, list]) => {
    list.sort((a, b) => (a.donor + a.hash < b.donor + b.hash ? -1 : 1));
    return Array.from({ length: Math.ceil(list.length / MOST) }, (_, i) => list.slice(i * MOST, (i + 1) * MOST));
  });
}

const count = {};
let text = '';
for (const sex of ['m', 'f']) {
  const mine = taken.filter((r) => r.sex === sex), donors = [], states = [];
  let parts = '', street = '';
  for (const part of PARTS) {
    const usual = choices(mine.filter((r) => r.part === part && r.donor === '-')), rare = choices(mine.filter((r) => r.part === part && r.donor !== '-'));
    if (!usual.length && !rare.length) continue;
    count[part] = `${count[part] ? count[part] + ', ' : ''}${sex} ${usual.flat().length} + ${rare.flat().length}`;
    for (const r of usual.flat()) if (r.state !== '-') states.push(`["${r.hash}"] = "${r.state}"`);
    parts += `\t\t\t${part} = {${usual.length ? ` ${usual.map((c) => `"${c.map((r) => r.hash).join(' ')}"`).join(', ')} ` : ''}},\n`;
    if (!rare.length) continue;
    const lines = rare.map((c) => {
      let last;
      return c.map((r) => {
        if (!donors.includes(r.donor)) donors.push(r.donor);
        const who = r.donor === last ? '' : `@${donors.indexOf(r.donor) + 1} `; last = r.donor;
        return who + (r.state === '-' ? r.hash : `${r.hash}:${r.state}`);
      }).join(' ');
    });
    street += `\t\t\t${part} = [[\n${lines.join('\n')}\n]],\n`;
  }
  text += `\t${sex} = {\n\t\tparts = {\n${parts}\t\t},\n\t\tstates = {${states.length ? ` ${states.join(', ')} ` : ''}},\n\t\tstreet = { -- only one of the street people has these: the setting \`street\`\n${street}\t\t\tdonors = [[\n${donors.join('\n')}\n]],\n\t\t},\n\t},\n`;
}
const words = (rows) => [...new Set(rows.map((r) => r.hash))].sort().join(' ');
const jackets = all.filter((r) => r.part === 'vest' && r.in_xel === '1');
writeFileSync(join(root, 'resources/xel_character/gear.luau'), `-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Teeth, vests, belts, badges and bags. Written by tools/gear.mjs: change that, not this.
-- ${tried ? 'Each was put on somebody in the game. The teeth were not seen, behind closed lips.' : 'PROVISIONAL: nobody has tried them in the game yet.'}

Gear = {
${text}	-- Jackets of the street people that the game counts as vests: one or the other.
	vests = "${words(jackets)}",
	-- What the police wear: the setting \`police\`.
	police = "${words([...taken, ...jackets].filter((r) => POLICE.test(r.type) || POLICE_TOO.includes(r.hash)))}",
}
`);
console.log(`xel_character/gear.luau: ${taken.length} pieces${tried ? '' : ', PROVISIONAL (no gardees.tsv)'} (everybody's + the street people's)`);
const waiting = tried && existsSync(join(folder, 'resultats.tsv')) ? read('resultats.tsv').filter((r) => r.answer === '-').length : 0;
if (waiting) console.log(`  ${waiting} pieces have no answer from the game yet: they are left out`);
for (const part of PARTS) console.log(`  ${part.padEnd(7)}${count[part] ?? 'none'}`);
