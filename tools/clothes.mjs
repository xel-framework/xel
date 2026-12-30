/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Writes the clothes of xel_clothing and xel_character from a table of garments, one to a line, tabs between:
//   node tools/clothes.mjs garments.tsv
//   hash  type  m|f  style  state     state: how it is worn when it has no plain way, else "-"
// The lines of a style are its colours, in order. What is there already keeps its place, in both: the pictures of
// xel_character go by it (a style in EMPTY goes out: take its picture out of the sheet too). Run again, it changes nothing.
//   xel_clothing/clothes.luau    written anew
//   xel_character/looks.luau     colours added to the styles it has, then the styles it lacks, at the end of each part
//   xel_character/sheets.luau    how many pictures a sheet has: what comes after has none yet
//   node tools/clothes.mjs --street street.tsv
// writes the clothes only one of the street people has (the setting `street` of xel_character), one column more:
//   hash  type  m|f  style  state  donor     donor: the model of who has it, "-" when the body itself does
//   xel_character/street_m.luau, street_f.luau     written anew
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

// Where each type is worn. What isn't in a list is left out: pads, wigs, diving
// tanks, and what police, rescue and building sites wear.
const SLOTS = {
  top: ['tshirtcrewneck', 'tshirtcrop', 'tshirthenley', 'tshirtpolo', 'tshirtraglan', 'tshirtscoop', 'tshirtvneck', 'tshirtoffshoulder', 'tshirtsports',
    'tanktopcasual', 'tanktopcropped', 'tanktopsports', 'shirtcasual', 'shirtcrop', 'shirtcuban', 'shirtdress', 'shirtblouse', 'sweatshirtcrewneck',
    'sweatshirtvneck', 'sweatshirtzipneck', 'sweatshirtturtleneck', 'hoodiepullover', 'hoodiezip'],
  jacket: ['jacketbaseball', 'jacketbiker', 'jacketblazer', 'jacketblouson', 'jacketbomber', 'jacketcardigan', 'jacketchore',
    'jacketdenim', 'jacketfield', 'jacketfur', 'jacketharrington', 'jacketracer', 'jacketshacket', 'jacketsuit', 'jackettrack', 'jacketrobe',
    'giletcasual', 'giletbiker', 'vestnolapel'],
  whole: ['dresscocktail', 'dressmini', 'dresssun', 'dresstunic', 'dressblouson', 'dressjumpsuit', 'fullbodyromper', 'fullbodysport', 'fullbodyboilersuit',
    'fullbodyoveralls', 'fullbodyscuba', 'costumeanimal'],
  legs: ['pantsjeans', 'pantscargo', 'pantschinos', 'pantscropped', 'pantsdress', 'pantsleggings', 'pantstrack', 'pantswork', 'shortscargo',
    'shortscasual', 'shortschinos', 'shortshotpants', 'shortsjeans', 'shortssports', 'shortstrack', 'shortswork', 'shortsboard', 'shortsswim',
    'skirtpencil', 'skirttube', 'skirtboho'],
  socks: ['sockssports'],
  shoes: ['shoessneakers', 'shoescanvas', 'shoessports', 'shoesbrogues', 'shoesderby', 'shoesloafers', 'shoesmoccasin', 'shoesboat', 'shoesoxford', 'shoesmonk',
    'shoescourts', 'shoessandals', 'shoesflipflops', 'shoesslippers', 'shoesclogs', 'shoesflippers', 'shoesnovelty', 'bootsankle', 'bootsbiker', 'bootscasual',
    'bootscombat', 'bootscowboy', 'bootshiking', 'bootskneehigh', 'bootslong', 'bootslogger', 'bootsmotorcross', 'bootswork'],
  gloves: ['glovescasual', 'glovessports', 'glovestactical', 'gloveswork', 'gloveschemical', 'glovesdisposable', 'glovesnovelty'],
  hat: ['hatcapcasual', 'hatbeanie', 'hatboater', 'hatbucket', 'hatcowboy', 'hatfedora', 'hatflatcap', 'hatsun', 'hattophat', 'hatvisor', 'hatcaparmy',
    'bandanaheadband', 'bandanapirate', 'helmetmotor', 'helmetcycle'],
  eyes: ['shadesaviators', 'shadesbutterfly', 'shadescateye', 'shadesnovelty', 'shadesrectangle', 'shadesround', 'shadessafety', 'shadesshield', 'shadessports',
    'shadessquare', 'shadeswrap', 'specsrectangle', 'specsround', 'specssquare', 'specssafety', 'gogglessafety', 'gogglessports', 'gogglestech'],
  face: ['wrapbandana', 'wrapbalaclava', 'wrapneckgaiter', 'masksnovelty', 'masksmasquerade', 'maskssurgical', 'masksrespirator', 'masksdiving'],
  wrist: ['watchcasual', 'watchdress', 'watchsports', 'watchsmart', 'watchblancgiroux', 'watchcrowex', 'watchnovak', 'braceletbangle', 'braceletbeaded',
    'braceletchain', 'braceletwoven'],
  neck: ['necklacechain', 'necklacependant', 'necklacebead', 'necklacebeaded', 'necklacemulti', 'necklaceriviere', 'neckweartie'],
};
const ORDER = Object.keys(SLOTS);
// The parts of xel_character that aren't called as the slots are, and what only it has.
const PART = { whole: 'dress', eyes: 'glasses', face: 'mask' };
const ONLY = { ring: ['ringsassort', 'ringssignet'], piercing: ['piercingsdangle', 'piercingsdrop', 'piercingshoop', 'piercingsmulti', 'piercingsstud'] };
// What only the street people have, more kinds of the same parts. Belts, badges, holsters, bags and pads have no part yet.
// Swimwear and underwear are worn as a top, as trousers or as a dress: the plain underwear of every character stays beneath, so nobody is ever bare.
const STREET = {
  top: ['shirtduty', 'shirttactical', 'tshirtscrubs', 'basetopscrew', 'basetopssports', 'basetopstights', 'bodicebustier', 'bodicecorset', 'brabalcony',
    'brabikini', 'brafullcup', 'brasports', 'brastrapless', 'bratriangle'],
  jacket: ['apronbib', 'apronwaist', 'armortorsolaw', 'armortorsomilitary', 'armortorsoswat', 'coatmedical', 'coatrain', 'coatturnout', 'gilethivis',
    'giletlifevest', 'vestshawlcollar'],
  dress: ['dressplaysuit', 'dresswrap', 'fullbodyflightsuit', 'bodysuitsport', 'dressnightgown', 'fullbodybodysuit', 'lingeriebodysuit', 'swimsuithalter',
    'swimsuitlongsleeve', 'swimsuitplunge', 'swimsuitsport', 'swimsuittankini'],
  legs: ['pantsduty', 'pantspyjama', 'pantsscrubs', 'pantstactical', 'pantsturnout', 'basebottomssports', 'basebottomstights', 'undiesboxers', 'undiesbriefs',
    'undiesgstring', 'undieshipshorts', 'undiesjammers', 'undiesswimming', 'undiestanga', 'undiesthong'],
  shoes: ['bootsriding', 'bootstactical', 'bootswinter', 'shoescovers', 'shoestactical'],
  gloves: ['glovesheatresistant'],
  hat: ['fittedshowercap', 'hatuniform', 'helmetfirefighter', 'helmetsafety', 'helmettactical', 'schelmetgeneric'],
  glasses: ['specsaviators', 'specsbutterfly', 'specscateye'],
  mask: ['masksdust', 'masksgas', 'maskstactical', 'wraphood', 'wrapscuba'],
  neck: ['necklacechoker', 'necklacefestoon', 'necklacewoven', 'neckwearbowtie', 'neckwearpussybow', 'neckwearsailortie', 'neckwearstethoscope', 'towelneck'],
  watch: ['watchmedici'], bracelet: ['braceletdiamond', 'braceletmulti'], ring: ['ringsbiker', 'ringsice', 'ringsmulti'],
};
// The game takes these and draws nothing: seen in game, in several colours, up to 12 seconds after they were put on.
const EMPTY = ['f pantsleggings 001', 'f pantsleggings 002', 'f pantsleggings 005', 'f pantsleggings 008', 'f dressjumpsuit 000', 'f fullbodyboilersuit 000'];
const HOLE = ['b6776ef6']; // takes the hips away with the underwear, and shows a hole
const partOf = (type) => {
  const slot = ORDER.find((s) => SLOTS[s].includes(type));
  if (slot === 'wrist') return type.startsWith('watch') ? 'watch' : 'bracelet';
  return slot ? PART[slot] ?? slot : Object.keys(ONLY).find((p) => ONLY[p].includes(type));
};
const HEAD = '-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.\n';

const at = (file) => join(dirname(fileURLToPath(import.meta.url)), '../resources', file);
const read = (file) => readFileSync(at(file), 'utf8');
if (process.argv[2] === '--street') { street(process.argv[3]); process.exit(); }
const listed = readFileSync(process.argv[2], 'utf8').split('\n').filter(Boolean).map((line) => {
  const [hash, type, sex, style, state] = line.split('\t');
  if (!/^[0-9a-f]{8}$/.test(hash) || !/^[mf]$/.test(sex) || !/^(-|[0-9a-f]{8})$/.test(state)) throw new Error(`not a garment: ${line}`);
  return { hash, type, sex, style, state };
});
const empty = (g) => EMPTY.includes(`${g.sex} ${g.type} ${g.style}`);
const garments = listed.filter((g) => !empty(g) && !HOLE.includes(g.hash)), gone = new Set([...HOLE, ...listed.filter(empty).map((g) => g.hash)]);
const byHash = new Map(garments.map((g) => [g.hash, g]));
const styles = { m: new Map(), f: new Map() }; // "type style" -> its hashes
for (const g of garments) {
  const key = `${g.type} ${g.style}`;
  if (!styles[g.sex].has(key)) styles[g.sex].set(key, []);
  styles[g.sex].get(key).push(g.hash);
}
const keyOf = (hash) => { const g = byHash.get(hash); return g && `${g.type} ${g.style}`; };

// What `texts` ("hash hash ...", one to a style) has already, with the colours it lacks. `used`: the styles met.
function grown(sex, texts, used, wanted) {
  texts = texts.map((text) => text.split(' ').filter((hash) => !gone.has(hash)).join(' ')).filter(Boolean);
  const have = new Set(texts.join(' ').split(' '));
  return texts.map((text) => {
    const all = text.split(' ');
    for (const key of new Set(all.map(keyOf))) {
      if (!key || used.has(key) || !wanted(key.split(' ')[0])) continue;
      used.add(key);
      for (const hash of styles[sex].get(key)) if (!have.has(hash)) { have.add(hash); all.push(hash); }
    }
    return all.join(' ');
  });
}
const blocks = (text) => { const [m, f] = text.split('\n\tf = {'); return { m, f }; };

// ---------------------------------------------------------------- xel_clothing

const old = blocks(read('xel_clothing/clothes.luau'));
let count = 0;
let out = `${HEAD}-- What can be worn, by sex and by where it is worn: {type, then for each style its colours}.
-- Written by tools/clothes.mjs: change that, not this. The names behind the hashes come from
-- the community hash database of NotHGM (MIT licence), checked there against real saves.

Clothes = {
`;
for (const sex of ['m', 'f']) {
  const had = Object.fromEntries([...old[sex].matchAll(/\{ "(\w+)",\n([\s\S]*?)\n\t\t\t\}/g)].map(([, type, body]) => [type, [...body.matchAll(/"([0-9a-f ]+)"/g)].map((x) => x[1])]));
  out += `\t${sex} = {\n`;
  for (const slot of ORDER) {
    let part = '';
    for (const type of SLOTS[slot]) {
      const used = new Set();
      const list = grown(sex, had[type] ?? [], used, (t) => t === type);
      for (const [key, hashes] of styles[sex]) if (key.startsWith(`${type} `) && !used.has(key)) list.push(hashes.join(' '));
      count += list.join(' ').split(' ').filter(Boolean).length;
      if (list.length) part += `\t\t\t{ "${type}",\n${list.map((s) => `\t\t\t\t"${s}",\n`).join('')}\t\t\t},\n`;
    }
    if (part) out += `\t\t${slot} = {\n${part}\t\t},\n`;
  }
  out += '\t},\n';
}
writeFileSync(at('xel_clothing/clothes.luau'), `${out}}\n`);
console.log(`xel_clothing: ${count} pieces`);

// ---------------------------------------------------------------- xel_character

const looks = blocks(read('xel_character/looks.luau')), sheets = blocks(read('xel_character/sheets.luau'));
const PARTS = [...new Set([...ORDER.flatMap((s) => (s === 'wrist' ? ['watch', 'bracelet'] : [PART[s] ?? s])), ...Object.keys(ONLY)])];
let added = 0;
for (const sex of ['m', 'f']) {
  const states = new Set([...looks[sex].matchAll(/\["([0-9a-f]{8})"\] = "[0-9a-f]{8}"/g)].map((x) => x[1]));
  const fresh = [];
  for (const part of PARTS) {
    const line = new RegExp(`\\n\\t\\t\\t${part} = \\{ (.*) \\},`), found = looks[sex].match(line);
    const had = found ? [...found[1].matchAll(/"([0-9a-f ]+)"/g)].map((x) => x[1]) : [];
    const used = new Set(), list = grown(sex, had, used, (type) => partOf(type) === part);
    for (const [key, hashes] of styles[sex]) if (partOf(key.split(' ')[0]) === part && !used.has(key)) list.push(hashes.join(' '));
    if (!list.length) continue;
    const before = new Set(had.join(' ').split(' '));
    fresh.push(...list.join(' ').split(' ').filter((h) => !before.has(h)));
    const text = `\n\t\t\t${part} = { ${list.map((s) => `"${s}"`).join(', ')} },`;
    looks[sex] = found ? looks[sex].replace(line, () => text) : looks[sex].replace(/(\n\t\t\tshoes = )/, (x) => text + x);
    // The pictures there are, before anything came after them.
    sheets[sex] = sheets[sex].replace(new RegExp(`(\\n\\t\\t${part} = \\{ [^}]*rows = \\d+) \\}`), (_, x) => `${x}, count = ${had.length} }`);
  }
  added += fresh.length;
  const more = fresh.filter((h) => byHash.get(h).state !== '-' && !states.has(h)).sort().map((h) => `\n\t\t\t["${h}"] = "${byHash.get(h).state}",`).join('');
  looks[sex] = looks[sex].replace(/\n\t\t\},\n\t\tsides = \{/, (x) => more + x);
}
writeFileSync(at('xel_character/looks.luau'), `${looks.m}\n\tf = {${looks.f}`);
writeFileSync(at('xel_character/sheets.luau'), `${sheets.m}\n\tf = {${sheets.f}`);
console.log(`xel_character: ${added} pieces added`);

// ---------------------------------------------------------------- what only the street people have

// A text for each part, one style to a line: "@4 hash hash:state @7 hash", who has them (their place in `donors`, 0 for
// nobody) before the pieces. The scripts search these texts as they are: nothing is read when the game starts.
function street(file) {
  const MOST = 40; // colours in one choice: more can't be told apart on the page
  const have = new Set([read('xel_clothing/clothes.luau'), read('xel_character/looks.luau')].flatMap((text) => text.match(/\b[0-9a-f]{8}\b/g)));
  const all = { m: new Map(), f: new Map() }, none = {};
  for (const line of readFileSync(file, 'utf8').split('\n').filter(Boolean)) {
    const [hash, type, sex, style, state, donor] = line.split('\t');
    if (!/^[0-9a-f]{8}$/.test(hash) || !/^[mf]$/.test(sex) || !/^(-|[0-9a-f]{8})$/.test(state) || !/^(-|[0-9a-f]{16})$/.test(donor)) throw new Error(`not a garment: ${line}`);
    const part = partOf(type) ?? Object.keys(STREET).find((p) => STREET[p].includes(type));
    if (!part) { none[type] = (none[type] ?? 0) + 1; continue; }
    if (have.has(hash) || HOLE.includes(hash) || EMPTY.includes(`${sex} ${type} ${style}`)) continue;
    have.add(hash);
    const styles = all[sex].get(part) ?? all[sex].set(part, new Map()).get(part), key = `${type} ${style}`;
    if (!styles.has(key)) styles.set(key, []);
    styles.get(key).push({ donor, piece: state === '-' ? hash : `${hash}:${state}` });
  }
  for (const sex of ['m', 'f']) {
    const donors = [], place = (donor) => { if (donor === '-') return 0; if (!donors.includes(donor)) donors.push(donor); return donors.indexOf(donor) + 1; };
    let body = '', pieces = 0, choices = 0;
    for (const [part, styles] of [...all[sex]].sort()) {
      const lines = [];
      for (const [, list] of [...styles].sort()) {
        list.sort((a, b) => (a.donor + a.piece < b.donor + b.piece ? -1 : 1));
        for (let i = 0; i < list.length; i += MOST) {
          let last = null;
          lines.push(list.slice(i, i + MOST).map((g) => { const who = g.donor === last ? '' : `@${place(g.donor)} `; last = g.donor; return who + g.piece; }).join(' '));
        }
        pieces += list.length;
      }
      choices += lines.length;
      body += `\t${part} = [[\n${lines.join('\n')}\n]],\n`;
    }
    writeFileSync(at(`xel_character/street_${sex}.luau`), `${HEAD}-- Clothes only one of the game's street people has, for ${sex === 'm' ? 'men' : 'women'}: the setting \`street\`. Written by tools/clothes.mjs: change that, not this.

Street = Street or {}
Street.${sex} = {
	donors = [[
${donors.join('\n')}
]],
${body}}
`);
    console.log(`xel_character/street_${sex}.luau: ${pieces} pieces in ${choices} choices, of ${donors.length} people`);
  }
  console.log(`no part yet: ${Object.values(none).reduce((a, b) => a + b, 0)} (${Object.entries(none).map(([t, n]) => `${t} ${n}`).join(', ')})`);
}
