/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Writes the clothes of xel_clothing and xel_character from a table of garments, one to a line, tabs between:
//   node tools/clothes.mjs garments.tsv
//   hash  type  m|f  style  state     state: how it is worn when it has no plain way, else "-"
// The lines of a style are its colours, in order. What is there already keeps its place, in both: the pictures of
// xel_character go by it. Run again, it changes nothing.
//   xel_clothing/clothes.luau    written anew
//   xel_character/looks.luau     colours added to the styles it has, then the styles it lacks, at the end of each part
//   xel_character/sheets.luau    how many pictures a sheet has: what comes after has none yet
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

// Where each type is worn. What isn't in a list is left out: underwear, sports underwear, swimsuits, pads, wigs, diving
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
const partOf = (type) => {
  const slot = ORDER.find((s) => SLOTS[s].includes(type));
  if (slot === 'wrist') return type.startsWith('watch') ? 'watch' : 'bracelet';
  return slot ? PART[slot] ?? slot : Object.keys(ONLY).find((p) => ONLY[p].includes(type));
};
const HEAD = '-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.\n';

const at = (file) => join(dirname(fileURLToPath(import.meta.url)), '../resources', file);
const read = (file) => readFileSync(at(file), 'utf8');
const garments = readFileSync(process.argv[2], 'utf8').split('\n').filter(Boolean).map((line) => {
  const [hash, type, sex, style, state] = line.split('\t');
  if (!/^[0-9a-f]{8}$/.test(hash) || !/^[mf]$/.test(sex) || !/^(-|[0-9a-f]{8})$/.test(state)) throw new Error(`not a garment: ${line}`);
  return { hash, type, sex, style, state };
});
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
