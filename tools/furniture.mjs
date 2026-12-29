/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Writes resources/xel_housing/pieces.luau from a list of the game's names, one to a line:
//   node tools/furniture.mjs names.txt
// What players may take out of their rooms, by what it is called. A number that isn't in it stays where it is: walls, floors, doors,
// windows, pipes, and whatever we can't tell from those.
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { model } from './model.mjs';

const NEVER = /door|window|elevator|widget|gate_|garage|fence|railing|stair|decal|doorframe|_ld_|elec(tric)?box|pipe|vent_|sprinkler|socket|lightswitch|cctv|barrier|partition|pillar|escalator|_atm|vending|vehicle|wreck|trailer|_uld_|container_ship|scaffold|crane|proxy|_pxy|_lod|shell|glass_pane|_ped_|weapon|_gun|ammo|cargo_ship|billboard|traffic|kerb|manhole/;
// The first that fits is its word: words in resources/xel_housing/config.luau.
const WORDS = [
  ['sofa', /sofa|couch|seating/], ['stool', /stool|ottoman|pouffe/], ['chair', /chair|recliner|lounger|_bench(_|$)/],
  ['bed', /(^|_)bed(_|$)|mattress|_crib/], ['pillow', /pillow|cushion|blanket|duvet|bedding/],
  ['lamp', /_light_(floor|table|sconce|globe|oil|love|pineapple|workbench|box|kitchen)|_lamp|floorlight|worklight|candle|walllight/],
  ['ceiling', /ceilinglight|_light_|chandelier|ceiling_?fan/],
  ['tv', /_tv_|television|projector/], ['computer', /monitor|computer|laptop|_pc_|keyboard|desktop|printer|server/],
  ['sound', /speaker|stereo|turntable|radio|record_|_amp_|jukebox|_dj_/], ['music', /guitar|piano|drum(s|kit)|instrument/],
  ['desk', /(^|_)desk(_|$)/], ['workbench', /workbench|tool_bench/], ['table', /table(_|$)|counter|worktop|sideboard/],
  ['storage', /cabinet|cupboard|drawer|dresser|wardrobe|locker|shel(f|v)|bookcase|(^|_)rack|storage|toolchest|kitchen_units|(^|_)safe_/],
  ['fridge', /fridge|freezer|cooler|coolbox|chiller/], ['cooker', /oven|stove|cooker|microwave|(^|_)hob_|grill|bbq|toaster|kettle|coffee_?mach/],
  ['laundry', /washing|dryer|laundry|ironing/], ['bathroom', /toilet|bath(tub)?_|shower|sink|basin|faucet|towel/],
  ['plant', /^veg_|plant|vase|flower|terrarium/], ['rug', /_rug|carpet|_mat_/], ['curtain', /curtain|blind_|drape/],
  ['mirror', /mirror/], ['picture', /wall_?art|painting|poster|picture|canvas|_frame|photo|calendar|_art_|flag_|pennant/], ['clock', /clock/],
  ['fan', /(^|_)fan_|aircon|heater|humidifier/], ['ornament', /_orn|statue|trophy|sculpture|globe|decor|figur|aquarium|_toy|balloon|bunting|mannequin/],
  ['game', /arcade|pool_(table|cue|ball)|dartboard|boardgame|gym|dumbbell|weight|treadmill|boxing|football|golf|sports|surfboard/],
  ['book', /book|magazine|leaflet|paper|folder|dvd|_cd_|vinyl|clipboard/], ['bin', /(^|_)bin_|binbag|bucket|basket/],
  ['box', /(^|_)box|crate|luggage|suitcase|carton|barrel|pallet|toolbox|_case_/], ['rubbish', /_rub_|rubbish|debris|scrap|_shit/],
  ['clothes', /shoe|cloth|hanger|helmet|_bag_|backpack/],
  ['food', /food|drink|bottle|beer|wine|soda|cup_|mug|glass|plate|bowl|pan_|_pot_|cutlery|knife|bread|produce|snack|candy|juice|milk|coke|cereal|canned|sauce|liquor|vodka|whiskey|rum_|gin_|tequila|champagne|utensil|jar_|jug|tray|spice|season|sugar|grocery|pizza/],
  ['thing', /clutter|dishrack|_tub_|container_01|phone|remote|ashtray|cigar|medicine|pill|tissue|toiletr|soap|shampoo|cleaner|spray|tool|tablet|camera|extinguisher|lighter|headphone|console|cables|tape_|notepad|pen(cil)?_|stationery|jewel|cosmetic|makeup|perfume|umbrella|mop_|broom|vacuum|ladder|hoover/],
];
const names = [...new Set(readFileSync(process.argv[2], 'utf8').split(/\s+/).filter(Boolean))].sort();
const by = {}, seen = {};
let n = 0;
for (const name of names) {
  if (!/^(prop_am|mint|veg_pot|prefab_am)/.test(name) || NEVER.test(name) || /_rug/.test(name) && /[a-z]rugs?_l|raul/.test(name)) continue;
  const word = WORDS.find(([, fits]) => fits.test(name))?.[0];
  if (!word) continue;
  // Eight digits of the sixteen are enough to tell them apart.
  const id = model(name).slice(2, 10);
  if (seen[id]) { if (seen[id] !== word) throw new Error(`two names for ${id}`); continue; }
  seen[id] = word; (by[word] ??= []).push(id); n++;
}
const text = `-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Written by tools/furniture.mjs: don't edit. What may be taken out of a property, by what it is: the first eight digits of the number of
-- each of the game's objects. What isn't in here stays where it is: walls, floors, doors, windows.
local LISTS = {
${WORDS.map(([w]) => `\t${w} = "${(by[w] ?? []).sort().join('')}",`).join('\n')}
}
Pieces = {} :: { [string]: string } -- eight digits -> its word
for word, list in LISTS do
	for i = 1, #list, 8 do
		Pieces[list:sub(i, i + 7)] = word
	end
end

-- "sofa", "bed"...: what an object of the game is, or nil for one that stays.
function Pieces_word(model: any): string?
	return type(model) == "string" and #model == 18 and Pieces[model:sub(3, 10)] or nil
end
`;
const out = join(dirname(fileURLToPath(import.meta.url)), '../resources/xel_housing/pieces.luau');
writeFileSync(out, text);
console.log(`${n} objects, ${Math.round(text.length / 1024)} KB`);
for (const [w] of WORDS) console.log(w, (by[w] ?? []).length);
