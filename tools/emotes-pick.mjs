/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Adds gestures to resources/xel_emotes/emotes.luau from the list of the game's animations.
// `node tools/emotes-pick.mjs path/to/animations.txt.gz` (a line for each dictionary: its name, a tab, where it was found, a tab, then
// name,seconds of its clips with | between them). The list isn't in this repository. With --check after it, it writes nothing, and fails when a gesture of the file isn't in the list.
//
// What is in the file stays, under the same name: players know them. Only clips that aren't there yet are added,
// by the rules below, so running it twice changes nothing. A word that EmoteWords lacks stops it.
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { gunzipSync } from 'node:zlib';
import { fileURLToPath } from 'node:url';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');
const FILE = join(ROOT, 'resources/xel_emotes/emotes.luau');

const list = process.argv[2];
if (!list) { console.error('Usage: node tools/emotes-pick.mjs path/to/animations.txt.gz [--check]'); process.exit(2); }

const clips = new Map(); // dictionary -> the clips in it
for (const line of gunzipSync(readFileSync(list)).toString().trimEnd().split('\n')) {
  const [dict, , names] = line.split('\t');
  clips.set(dict, new Set(names.split('|').map(c => c.split(',')[0])));
}
const dicts = [...clips.keys()].sort();

// ------------------------------------------------------------------ never, wherever it comes from
// Nothing sexual, no nudity, nothing of a strip club, by the words in either name.
const NEVER = /sexy|twerk|stripper|strip_club|makeitrain|@joh(@|$)|@club@|lewd|dance_grind|butt_|bikini|dildo|jerk|jack_?off|flirt|seduc|@pee(@|$)|kiss|eat_me|double_finger|private_dance|handsy|(^|[_@])sex/;
// Weapons, additive and partial clips, one's own view, the halves that move an object.
const NOT = /rifle|pistol|longarm|shortarm|weapon|@wep_|_add(_|$|@)|additive|_fp$|@lod(@|$)|creatures|@cam(eras)?(@|$)|_cam$|_object_|attach|reference|_ref$/;
const fine = (dict, clip) => !NEVER.test(dict) && !NEVER.test(clip) && !NOT.test(dict) && !NOT.test(clip);

// ------------------------------------------------------------------ the file as it is
const source = readFileSync(FILE, 'utf8').replaceAll('\r\n', '\n');
const ROW = /^\t\{ "([^"]+)", "([^"]+)", "([^"]+)", "([^"]*)"(?:, "([mf]?)")?(?:, (\d+))? \},$/gm;
const at = source.indexOf('Emotes = {\n') + 'Emotes = {\n'.length, end = source.indexOf('\n}\n', at) + 1;
const rows = [...source.slice(at, end).matchAll(ROW)].map(([, name, group, place, words, sex, once]) => ({ name, group, place, words, sex: sex || '', once: Number(once) || 0 }));
const names = new Set(rows.map(r => r.name));

// As server.luau reads a place.
const SEX = { m: 'male', f: 'female' };
const fill = (text, s) => text.replaceAll('{sex}', SEX[s]).replaceAll('{s}', s);
const full = place => {
  const i = place.indexOf(':');
  return i < 0 ? [`ambient@scenarios@${place}@{sex}_a@average@base`, 'base'] : [place.slice(0, i).replace(/^~/, 'ambient@scenarios@'), place.slice(i + 1)];
};
const there = (dict, clip, s) => clips.get(fill(dict, s))?.has(fill(clip, s)) ?? false;
const key = (dict, clip, s) => `${fill(dict, s)}:${fill(clip, s)}`;
const used = new Set();
for (const r of rows) { const [d, c] = full(r.place); for (const s of r.sex ? [r.sex] : ['m', 'f']) used.add(key(d, c, s)); }

if (process.argv[3] === '--check') {
  const lost = rows.filter(r => { const [d, c] = full(r.place); return !(r.sex ? [r.sex] : ['m', 'f']).every(s => there(d, c, s)); });
  for (const r of lost) console.error(`${r.name}: the game has no ${r.place}`);
  console.log(`${rows.length} gestures, ${lost.length} not in the list`);
  process.exit(lost.length ? 1 : 0);
}

const free = name => { if (!names.has(name)) return name; let i = 2; while (names.has(`${name}_${i}`)) i++; return `${name}_${i}`; };
// One more gesture, if the game has it and it isn't there yet. once: seconds, for what is done one time.
function add(name, group, dict, clip, words, once = 0) {
  const sexes = ['m', 'f'].filter(s => there(dict, clip, s) && fine(fill(dict, s), fill(clip, s)) && !used.has(key(dict, clip, s)));
  if (!sexes.length) return false;
  for (const s of sexes) used.add(key(dict, clip, s));
  const sexed = /\{s(ex)?\}/.test(dict + clip);
  name = free(name);
  names.add(name);
  const scene = dict.match(/^ambient@scenarios@(.+)@\{sex\}_a@average@base$/);
  const only = sexed ? (sexes.length === 1 ? sexes[0] : '') : /(^|@)(male|m)(@|_|$)/.test(dict) ? 'm' : /(^|@)(female|f)(@|_|$)/.test(dict) ? 'f' : '';
  rows.push({ name, group, words, once, sex: only, place: scene && clip === 'base' ? scene[1] : `${dict.replace(/^ambient@scenarios@/, '~')}:${clip}` });
  return true;
}

// ------------------------------------------------------------------ 1. the poses of people in the street
// ambient@scenarios@<place>@<sex>_<a..d>@average@base, and the same with @idles: what they do meanwhile.
// Left out: in the water, inside a vehicle, the copies made for another chair or body size, half-poses for items.
const SKIP = /^(swim|itemuse|beachchair|beachchair_noarms)@|inpool|inwater|@interior@|@bus@|\d{3}cm|^shared@(sit|vehicle|stand)/;
// Picking up and putting down: the same movement for each tool, so one for each height.
const CARRY = /^carry@(pickup|putdown)@(box@1|sack@concrete|hammer@counter|drink@ontable|golfclub@ground|grabberarm@trashbag@ground)$/;
const PULLUP = 'prop@pullupbar@pullup_205cm'; // only made by size
const places = new Map(); // place -> the letters of the people who have it
for (const d of dicts) {
  const m = d.match(/^ambient@scenarios@(.+?)@(?:fe)?male_([a-d])@average@base$/);
  if (!m || !clips.get(d).has('base') || d.includes('creatures')) continue;
  if (m[1] !== PULLUP && SKIP.test(m[1]) || m[1].startsWith('carry@') && !CARRY.test(m[1])) continue;
  if (!places.has(m[1])) places.set(m[1], new Set());
  places.get(m[1]).add(m[2]);
}
const START = [ // how a place begins -> how its name does, and its first word
  [/^sit@ground@?/, 'sit', ''], [/^sit@/, '', ''], [/^lying@ground@?/, 'lie', ''], [/^lying@/, 'lie', ''],
  [/^cower@/, 'afraid', 'afraid'], [/^(prop|stand|carry)@/, '', ''], [/^vehicle@(exterior|interact)@/, '', ''],
  [/^lite@lying@ground@/, 'lie', ''], [/^lite@sit@ground@/, 'sit', ''], [/^lite@(sit|stand)@/, '', ''],
  [/^shared@lying@ground@/, 'lie', ''], [/^shared@/, '', ''],
];
const DROP = new Set(['generic', 'handheldfood', 'sandwich', 'noarmrest', 'average', '1', 'withrag', 'lside', 'rside', 'pullup_205cm']);
const SHORT = { intoxicateddrugunresponsive: 'outofit', withproprhand: 'onehand' };
const HOW_MUCH = { low: 'little', high: 'very' }; // scared; for a dance the same two are calm and lively
function sceneName(place) {
  const [re, name, word] = START.find(([r]) => r.test(place)) ?? [/^$/, '', ''];
  const rest = place.replace(re, '').split('@').filter(t => t && !DROP.has(t)).map(t => SHORT[t] ?? t);
  const said = rest.filter((t, i) => t !== 'dance' && !(i === 0 && t === 'lean')) // the group says it
    .map(t => (word === 'afraid' && HOW_MUCH[t]) || t);
  return [[name, ...(place.startsWith('lean@') ? rest.filter(t => t !== 'dance') : rest)].filter(Boolean).join('_'), [word, ...said].filter(Boolean).join(' ')];
}
function sceneGroup(p) {
  if (/@dance@|djbooth/.test(p) && !p.startsWith('lean')) return 'dance';
  if (/vomit|intoxicated|ondrugs/.test(p)) return 'hurt/ill';
  if (p.startsWith('cower@')) return 'fear/cower';
  if (p.startsWith('vehicle@')) return /@lean@|@drink@/.test(p) ? 'lean/car' : /@sit@/.test(p) ? 'seat/other' : /lying@onhood/.test(p) ? 'lying' : /admire/.test(p) ? 'attitude' : 'work/car';
  if (p.startsWith('prop@')) {
    if (/benchpress|cable|dipbar|exercisebike|latpull|legpress|pectoral|pullup|squatrack|treadmill|workoutbench/.test(p)) return 'workout/machine';
    if (/bbq|grill|cash|posiscreen|hostess/.test(p)) return 'work/shop';
    if (/generator|jackhammer|pressure/.test(p)) return 'work/build';
    if (/dumpster|garbage/.test(p)) return 'work/clean';
    return /hottub/.test(p) ? 'seat/other' : /pillpress/.test(p) ? 'work/other' : 'use/things';
  }
  if (p.startsWith('carry@')) return 'work/carry';
  if (p.startsWith('lean@')) return 'lean';
  if (/^((shared|lite)@)?lying@/.test(p)) return 'lying';
  if (/^(kneel|squat|shared@(kneel|crouch))/.test(p)) return 'kneel';
  if (/^(lite@)?sit@(ground|curb|steps)/.test(p)) return 'ground';
  if (/^(lite@)?sit@/.test(p)) return 'seat';
  if (/burpee|barbell/.test(p)) return 'workout';
  if (/@golf@/.test(p)) return 'sport';
  return /clean|chop|counter@|shopkeeper|flagger|trash|scan@|baggingpills|undercarriage/.test(p) && !/glasscase/.test(p) ? 'work' : 'attitude';
}
const old = new Map(rows.filter(r => !r.place.includes(':')).map(r => [r.place, r]));
for (const [place, letters] of [...places].sort(([a], [b]) => (a < b ? -1 : 1))) {
  const was = old.get(place);
  const [name, words] = was ? [was.name.replace(/_\d+$/, ''), was.words] : sceneName(place);
  const group = was ? was.group : sceneGroup(place);
  const dict = `ambient@scenarios@${place}@{sex}_`;
  // At most three of a place: the pose, another person's way of it, and what they do meanwhile.
  const is = (d, c) => used.has(key(d, c, 'm')) || used.has(key(d, c, 'f'));
  const bases = [...letters].sort().map(l => `${dict}${l}@average@base`);
  let n = bases.filter(d => is(d, 'base')).length;
  for (const d of bases) if (!is(d, 'base') && n < 2 && add(name, group, d, 'base', words)) n++;
  if (place.startsWith('carry@')) continue;
  for (const [idles, letter] of [['@idles@idle_med', 'd'], ['@idles@idle_med', 'e'], ['@idles@idle_lo', 'a'], ['@idles', 'a']]) {
    const d = `${dict}a@average${idles}`, c = `idle_${letter}`;
    if (is(d, c) || add(name, group, d, c, words)) break;
  }
}

// ------------------------------------------------------------------ 2. what hands say while talking
// <who>_<mood>_<gesture>_<height>_<hand>_<number>. Only those made standing, for someone in front. Up to four of
// each, men's and women's in turn.
const MOOD = {
  pos: 'happy', hap: 'happy', happy: 'happy', cheer: 'happy', greet: 'happy', laugh: 'happy', nod: 'happy', neutr: 'talk', neu: 'talk', neut: 'talk',
  frustr: 'annoyed', frust: 'annoyed', ann: 'annoyed', bored: 'annoyed', hurryup: 'annoyed', neg: 'no', dismiss: 'no', ang: 'angry', agg: 'angry', aggressive: 'angry',
  def: 'calming', defuse: 'calming', con: 'unsure', conf: 'unsure', cur: 'unsure', scar: 'scared', sca: 'scared', nerv: 'scared', desp: 'scared',
  mock: 'mocking', insult: 'mocking', surp: 'surprised', shock: 'surprised', emb: 'surprised', rel: 'relieved', relieved: 'relieved', firm: 'firm', stern: 'firm', brave: 'firm',
};
const GESTURE = {
  punct: '', punc: '', puncthold: '', taphands: 'clap', point: 'point', pointself: 'me', pointback: 'pointback', pointdown: 'pointdown', pointhead: 'head', shrug: 'shrug', shrugpunct: 'shrug',
  dismiss: 'dismiss', dismis: 'dismiss', stop: 'stop', openarms: 'openarms', openarm: 'openarms', cheer: 'cheering', greet: 'greet', wave: 'wave', touchchest: 'chest', chesttouch: 'chest',
  laugh: 'laugh', laughpunct: 'laugh', laughpoint: 'laugh', chuckle: 'laugh', midfinger: 'finger', lookaround: 'look', lookover: 'look', lookback: 'look', checkout: 'look', lookup: 'lookup',
  appease: 'appease', calmdown: 'appease', defuse: 'appease', headshake: 'headshake', disagree: 'headshake', headtouch: 'head', touchhead: 'head', touchface: 'face', coverface: 'coverface',
  retreat: 'stepback', beckon: 'comehere', come: 'comehere', comehere: 'comehere', wavein: 'comehere', handsup: 'handsup', armsup: 'handsup', nod: 'nod', chinup: 'nod', agree: 'nod',
  sigh: 'sigh', fists: 'fists', fist: 'fists', fistpunct: 'fists', fisttogether: 'fists', bicep: 'bicep', react: 'react', mock: 'mimic',
};
const ALONE = { cheer: 'cheering', greet: 'greet', laugh: 'laugh', nod: 'nod', dismiss: 'dismiss', hurryup: 'hurryup' }; // the mood is the gesture
const talk = new Map();
for (const d of dicts) {
  const m = d.match(/^gameplay@gestures@amb@((?:fe)?male)@.*@standing$/);
  if (!m || /target_behind|effeminate/.test(d)) continue;
  for (const c of clips.get(d)) {
    const t = c.split('_').slice(1).filter(x => !/^(\d+|lr|r|l|b|(front|side|cross)(low|mid|med|high))$/.test(x));
    const mood = MOOD[t[0]], gesture = ALONE[t[0]] ?? GESTURE[t[1]];
    if (!mood || gesture === undefined) continue;
    const k = `${mood} ${gesture}`;
    if (!talk.has(k)) talk.set(k, { male: new Map(), female: new Map() });
    const mine = talk.get(k)[m[1]], twin = c.replace(/^[^_]+_/, ''); // the same movement under two people's names
    if (!mine.has(twin)) mine.set(twin, [d, c]);
  }
}
for (const [k, { male, female }] of [...talk].sort(([a], [b]) => (a < b ? -1 : 1))) {
  const [mood, gesture] = k.split(' '), men = [...male.values()], women = [...female.values()];
  const name = ['talk', mood === 'talk' ? '' : mood, gesture].filter(Boolean).join('_');
  const words = [mood === 'talk' ? 'talking' : mood, gesture].filter(Boolean).join(' ');
  men.flatMap((x, i) => [x, women[i]]).concat(women.slice(men.length)).filter(Boolean).slice(0, gesture ? 4 : 6)
    .forEach(([d, c]) => add(name, `talk/${mood}`, d, c, words, 4));
}
for (const [kind, mood, word] of [['annoyed', 'annoyed', 'annoyed'], ['dismissive', 'no', 'no'], ['negative', 'no', 'no'], ['shocked_high', 'surprised', 'shocked'], ['shocked_low', 'surprised', 'shocked']])
  for (const who of ['{sex}@neutral', '{sex}@neutral@shouter']) {
    const d = `gameplay@gestures@amb@${who}@reacts@${kind}`;
    for (const c of [...new Set(['m', 'f'].flatMap(s => [...(clips.get(fill(d, s)) ?? [])]))].sort().slice(0, 3)) add(`react_${word}`, `talk/${mood}`, d, c, `${word} react`, 4);
  }

// ------------------------------------------------------------------ 3. ways of standing: up to three of each
const stances = new Map();
function stance(name, group, words, root, most = 3) {
  for (const [d, c] of [
    ['@stance_neutral', 'idle'], ['', 'idle'], ['@stance_left', 'idle'], ['@stance_left_wide', 'idle'],
    ['_var01@stance_neutral', 'idle'], ['_var02@stance_neutral', 'idle'], ['_var01', 'idle'], ['_var02', 'idle'], ['_var01', 'idle_var01'], ['_var02', 'idle_var02'],
    ['', 'idle_var01'], ['', 'idle_var02'], ['@var', 'idle_var_a'], ['@var', 'idle_var_b'], ['@idle_var_a', 'idle_var_a'], ['@idle_var_b', 'idle_var_b'], ['@stance_left@var', 'idle_var_a'],
  ]) {
    const dict = `gameplay@locomotion@{sex}_${root}${d}`, n = stances.get(root) ?? 0;
    const is = used.has(key(dict, c, 'm')) || used.has(key(dict, c, 'f'));
    if (n < most && (is || add(name, group, dict, c, words))) stances.set(root, n + 1);
  }
}
for (const [root, name, word] of [['body_type@muscle@normal', 'muscle', 'muscle'], ['body_type@xxl@normal', 'big', 'big'], ['cop@normal', 'police', 'police'], ['stoner', 'stoner', 'stoner'], ['tweaker', 'nervous', 'tweak']])
  stance(`stance_${name}`, 'attitude/style', word, `type@${root}@standing@idle`);
for (const v of ['01', '02', '03']) {
  stance('stance_beach', 'attitude/style', 'beach', `type@district@beach@var_${v}@normal@standing@idle`);
  stance('stance_casual', 'attitude/style', 'casual', `type@hotel_population@casual@var_${v}@normal@standing@idle`, 2);
  stance('stance_street', 'attitude/style', 'street', `type@district@slum@normal@standing@var_${v}@idle`, 2);
}
for (const v of ['01', '02']) for (const where of ['slum@homeless', 'homeless']) stance('stance_homeless', 'attitude/style', 'homeless', `type@district@${where}@var_${v}@normal@standing@idle`, 2);
for (const m of ['angry', 'brave', 'panic', 'relieved', 'sad', 'scared']) stance(`mood_${m}`, 'attitude/mood', m, `generic@emotion@${m}@standing@idle`);
for (const e of ['low', 'high']) stance('search', 'attitude', 'search', `generic@searching@standing@${e}_energy@indirect@idle`);
stance('dance_rock_onspot', 'dance', 'rock', 'generic@special@dance@rock@music_flourish@standing@idle');
stance('push_cart', 'work/carry', 'shoppingcart', 'generic@special@standing@shopping_cart@idle');
for (const [m, name, w] of [['generic@low', 'low', 'little'], ['generic@med', 'med', 'med'], ['generic@high', 'high', 'very'], ['angry@med', 'angry', 'angry'], ['happy@low', 'happy', 'happy'], ['happy@med', 'happy', 'happy'], ['sleepy@med', 'sleepy', 'sleepy']])
  stance(`drunk_${name}`, 'hurt/drunk', `drunk ${w}`, `generic@drunk@standing@${m}_drunk@idle`);
for (const [root, name, w] of [
  ['injured@standing@generic@idle', 'hurt', ''], ['injured@dazed@standing@idle', 'hurt_dazed', 'dazed'], ['injured@tazed@standing@idle', 'hurt_electric', 'electricshock'], ['injured@critical@standing@idle', 'hurt_badly', 'badly'],
  ['injured@critical_arm_r@standing@idle', 'hurt_arm', 'rightarm'], ['injured@critical_leg_r@standing@idle', 'hurt_leg', 'rightleg'], ['injured@right_leg@idle', 'hurt_leg', 'rightleg'], ['injured@left_leg@idle', 'hurt_leg_left', 'leftleg'],
  ['injured@critical_stomach@standing@idle', 'hurt_belly', 'belly'], ['injured@crit@kneel@idle@stance_l_w', 'hurt_kneel', 'kneel'], ['injured@crit@stand@idle@stance_l_w', 'hurt_badly', 'badly'], ['injured@crit@stand@idle_02@stance_l_w', 'hurt_badly', 'badly'],
]) stance(name, 'hurt/injured', `hurt ${w}`.trim(), `generic@${root}`);

// ------------------------------------------------------------------ 4. in the hand: food, drinks, smoking, papers, clothes
const ITEM = 'ambient@iteminteraction@';
const ACTS = { drink: ['chug_a', 'drink_a', 'drink_sip', 'chug', 'shotgun'], eat: ['eat_a', 'bite_a', 'chug_a'], smoke: ['drag_a', 'drag_1', 'pull', 'smoke_a', 'chug_a', 'chug'] };
const items = new Map(); // "drink can" -> its dictionaries
for (const d of dicts) {
  const m = d.match(/^ambient@iteminteraction@(drink|eat|smoke)@(?:multibite@)?([a-z]+)@righthand@(?:fe)?male/);
  if (!m || /transitions|sitting|generic/.test(d)) continue;
  const k = `${m[1]} ${m[2]}`;
  if (!items.has(k)) items.set(k, new Set());
  items.get(k).add(d.replace(/@(fe)?male/, '@{sex}'));
}
const odd = d => (/@x?high$/.test(d) ? 1000 : /@low$/.test(d) ? 2000 : 0) + d.length; // the hand at the height of the chest, then higher, then the plainest
for (const [k, set] of [...items].sort()) {
  const [verb, food] = k.split(' '), item = food === 'bar' ? 'snackbar' : food, ways = [...set].sort((a, b) => odd(a) - odd(b) || (a < b ? -1 : 1));
  const first = wanted => { for (const c of wanted) for (const d of ways) if (there(d, c, 'm') || there(d, c, 'f')) return [d, c]; };
  const act = first(ACTS[verb]), hold = first(['base', 'base_a', 'base_mid_a', 'base_mid', 'base_closed']);
  if (act) add(`${verb}_${item}`, `smoke/${verb}`, ...act, `${verb} ${item}`);
  if (hold) add(`hold_${item}`, `smoke/${verb}`, ...hold, `${item} hold`);
}
const papers = new Map();
for (const d of dicts) {
  const m = d.match(/^ambient@iteminteraction@inspection@(?:documents|container|misc|clothing@hat|clothing@shoe|clothing)@([a-z]+)@(?:[a-z0-9@]+@)?righthand(@|$)/);
  if (!m) continue;
  if (!papers.has(m[1])) papers.set(m[1], new Set());
  papers.get(m[1]).add(d.replace(/@(fe)?male/, '@{sex}'));
}
const OPEN = ['base_front_open_a', 'base_front_open', 'base', 'base_front', 'front_base', 'base_front_closed', 'inspect_base', 'front_inspect_base', 'pullout_1h'];
for (const [item, set] of [...papers].sort()) {
  const ways = [...set].sort((a, b) => a.length - b.length);
  const [d, c] = OPEN.flatMap(x => ways.map(w => [w, x])).find(([w, x]) => there(w, x, 'm') || there(w, x, 'f')) ?? [];
  if (d) add(`look_${item}`, 'use/papers', d, c, `look ${item}`);
}
const WEAR = `${ITEM}clothing@rh@`;
for (const [d, on, off] of [['from_hip@earbuds', 'equip_2h', 'unequip_2h'], ['from_hip@helmet', 'equip', 'unequip'], ['from_hip@mask', 'equip', 'unequip'], ['from_hip@sunglasses@2h', 'equip', 'unequip_face'], ['from_neck@bandana', 'equip', 'unequip']]) {
  const what = d.split('@')[1];
  add(`puton_${what}`, 'use/clothes', WEAR + d, on, `puton ${what}`, 4);
  add(`takeoff_${what}`, 'use/clothes', WEAR + d, off, `takeoff ${what}`, 4);
}
const SPRAY = `${ITEM}apply@spray@righthand@male@average`;
add('suncream_face', 'use/clothes', SPRAY, 'spray_face', 'applysuntanlotion face', 4);
add('suncream_body', 'use/clothes', SPRAY, 'spray_upperbody', 'applysuntanlotion chest', 4);
add('police_radio', 'work/other', `${ITEM}policeradio@rh@male`, 'base_buttonheld', 'police radio');
add('police_radio_crouch', 'work/other', `${ITEM}policeradio@rh@male`, 'base_buttonheld_crouch', 'police radio crouch');
add('car_key', 'use/things', `${ITEM}misc@fob@righthand@male`, 'unlock', 'carkey', 4);
add('money_count', 'use/things', `${ITEM}misc@moneystack@righthand@male@2h@mid`, 'chug', 'money count');
add('money_hold', 'use/things', `${ITEM}misc@moneystack@righthand@male@2h@low`, 'base', 'money hold');
add('selfie_peace', 'phone/selfie', `${ITEM}cellphone@rh@portrait@camera@selfie@poses`, 'peace_base', 'selfie peace');
add('selfie_thumbsup', 'phone/selfie', `${ITEM}cellphone@rh@portrait@camera@selfie@poses`, 'thumbsup_base', 'selfie thumbsup');
add('cellphone_scan', 'phone', `${ITEM}inspection@cellphone@scan@righthand@male@average`, 'long_scan_full', 'cellphone scan', 4);
for (const c of 'abc') add('seat_hot', 'seat/other', `${ITEM}seated@hot@both_arms@male_a@average@idles`, `idle_${c}`, 'hot');

// ------------------------------------------------------------------ 5. scared, held up
const PED = 'gameplay@interaction_ped@';
add('handsup', 'fear/held', 'gameplay@locomotion@{sex}_type@arrest@handsup@unarmed@normal', 'loop', 'handsup');
for (const [from, name, w] of [['on_foot', 'heldup', 'heldup'], ['on_knees', 'heldup_knees', 'heldup kneel'], ['on_ass', 'heldup_ground', 'heldup sitting'], ['on_foot_tough', 'heldup_tough', 'heldup tough'], ['on_knees_tough', 'heldup_knees_tough', 'heldup kneel tough'], ['on_ass_tough', 'heldup_ground_tough', 'heldup sitting tough']])
  ['idle', 'idle@variations@idle_a', 'idle@variations@idle_b', 'idle@variations@var_a', 'idle@variations@var_b', 'idle_hostage@var_a', 'idle_hostage@var_b']
    .filter(v => there(`${PED}intimidation@${from}@${v}`, 'idle', 'm')).slice(0, 3).forEach(v => add(name, 'fear/held', `${PED}intimidation@${from}@${v}`, 'idle', w));
for (const i of [1, 2, 3, 4]) add('tied', 'fear/held', `${PED}cower@{sex}@normal@direct@zip_tied@${i}@idle`, 'idle', 'tied');
for (const i of [1, 3, 4]) add('afraid_facing', 'fear/cower', `${PED}cower@{sex}@normal@direct@${i}@idle`, 'idle', 'afraid facing');
for (const [from, name, w] of [['standing', 'afraid', 'standing'], ['crouched', 'afraid_crouch', 'crouch'], ['ground@pose_a', 'afraid_ground', 'ground'], ['ground@pose_b', 'afraid_ground', 'ground']])
  for (const v of ['idle', 'idle@variation@idle_a', 'idle@variation@idle_b']) add(name, 'fear/cower', `${PED}cower@${from}@${v}`, 'idle', `afraid ${w}`);

// ------------------------------------------------------------------ 6. sports
const SPORT = 'gameplay@sports@';
for (const [d, name, fidgets] of [['baseball', 'baseball', 'abc'], ['pool', 'billiards', 'abcd'], ['volleyball', 'volleyball', 'abc'], ['am_football', 'football', ''], ['flyingdisc', 'frisbee', ''], ['tennis', 'tennis', '']]) {
  add(name, 'sport', `${SPORT}${d}@proto@loco@idle`, 'idle', name);
  for (const c of fidgets) add(name, 'sport', `${SPORT}${d}@proto@loco@idle@fidgets`, `fidget_${c}`, name);
}
add('billiards_aim', 'sport', `${SPORT}pool@proto@base`, 'aim', 'billiards aim');
const SHOT = `${SPORT}basketball@proto@loco@shots@`;
add('basketball_shoot', 'sport', `${SHOT}from_idle@jump_shot@ball_up`, 'shot_fwd_0', 'basketball throwing', 4);
add('basketball_layup', 'sport', `${SHOT}layup_shots@stationary`, 'layup_0_rh', 'basketball layup', 4);
const GOLF = `${SPORT}golf@proto@`;
add('golf', 'sport', `${GOLF}loco@idle`, 'idle', 'golf');
add('golf_swing', 'sport', `${GOLF}driver@release`, 'release_med_l90', 'golf swing', 4);
add('golf_putt', 'sport', `${GOLF}putter@release`, 'release_med_l90', 'golf putt', 4);
for (const c of 'abc') add('golf_happy', 'sport', `${GOLF}generic@shot_reacts@positive@high`, `react_${c}`, 'golf happy', 4);
for (const c of 'abc') add('golf_annoyed', 'sport', `${GOLF}generic@shot_reacts@negative@high`, `react_${c}`, 'golf annoyed', 4);
const FISH = `${SPORT}fishing@shore@`;
add('fishing_shore', 'sport', `${FISH}relaxed@idle`, 'idle', 'fishing');
add('fishing_ready', 'sport', `${FISH}precast@idle`, 'idle', 'fishing ready');
add('fishing_cast', 'sport', `${FISH}cast@release`, 'base', 'fishing throwing', 4);
for (const [c, w] of [['slow', 'slow'], ['med', 'med'], ['fast', 'fast']]) add(`fishing_reel_${c}`, 'sport', `${FISH}reeling@${c}`, 'reel', `fishing reel ${w}`);
for (const c of 'abcd') add('fishing_struggle', 'sport', `${FISH}hooked@struggle`, `struggle_${c}`, 'fishing struggle');
add('fishing_bait', 'sport', `${FISH}intro@bait_hook`, 'bait_hook', 'fishing bait', 6);
for (const c of 'abc') add('fishing_wait', 'sport', `${FISH}precast@idle@fidgets`, `fidget_${c}`, 'fishing wait');

// ------------------------------------------------------------------ 7. little scenes of the street
// Two people: each half is a gesture of its own, _a and _b, played facing each other.
const EVENT = 'scripted@non_interactive_events@';
function pair(name, group, dict, words, once = 8, clip = 'action') {
  add(`${name}_a`, group, EVENT + dict, `${clip}_ped_00`, `${words} persona`, once);
  add(`${name}_b`, group, EVENT + dict, `${clip}_ped_01`, `${words} personb`, once);
}
const TWO = 'interaction@', OLD = 'interaction@prototype@';
for (const [name, dict, words, clip] of [
  ['handshake', `${TWO}conversation_end@hand-shake@stand@1m_1f`, 'handshake'], ['handshake_long', 'gang@greet_handshake@elaborate@stand@2_male', 'handshake long', 'action_2_male'],
  ['handshake_bye', 'gang@goodbye_handshake@elaborate@2_male', 'handshake goodbye', 'action_2_male'], ['handshake_bench', `${OLD}conversation_end@hand-shake@sit@bench@2_male`, 'handshake bench'],
  ['fistbump', `${TWO}conversation_end@fist-bump@stand@1m_1f`, 'fistbump'], ['fistbump_bench', `${OLD}conversation_end@fist-bump@sit@bench@2_male`, 'fistbump bench'],
  ['shoulder_pat', `${OLD}conversation_end@pat-shoulder@stand@1m_1f`, 'shoulderpat'], ['hug', `${OLD}close_goodbye@warm-embrace@generic@stand@1m_1f`, 'hug'], ['high_five', 'workout@pushups@cheer_on@high_five@1m_1g', 'highfive'],
]) pair(name, 'greet/hello', dict, words, 8, clip);
for (const i of '0123') add('greet_friends', 'greet/hello', `${EVENT}hangouts@big_greeting`, `action_big_greeting_ped_0${i}`, 'greet friends', 8);
for (const [way, name, w] of [['point-fwd', 'ahead', 'ahead'], ['point-left', 'left', 'left'], ['point-right', 'right', 'right'], ['point-back-left', 'behind', 'behind'], ['thumb-back-left', 'thumb_left', 'thumb left'], ['thumb-back-right', 'thumb_right', 'thumb right']]) {
  const who = ['1m_1f', '1f_1m'].find(x => clips.has(`${EVENT}${OLD}get_directions@${way}@stand@${x}`));
  pair(`directions_${name}`, 'greet/together', `${OLD}get_directions@${way}@stand@${who}`, `directions ${w}`);
}
for (const [name, dict, words] of [
  ['toast_far', 'hangouts@prototype@drinking_aircheers_can@head-nod@1m_1f', 'toast far'], ['toast_low', 'hangouts@prototype@drinking_aircheers_can@low-key@1m_1f', 'toast discreet'],
  ['toast', 'hangouts@prototype@drinking_cheers_can@head-nod@1m_1f', 'toast'], ['toast_gulp', 'hangouts@prototype@drinking_cheers_can@big-gulp@1m_1f', 'toast biggulp'], ['shots', 'party@drinking_duo_shots@bar@chill@2f', 'shots bar'],
  ['showphone', 'hangouts@show_phone@stand@head-nod@1m_1f', 'showphone'], ['showphone_shrug', 'hangouts@show_phone@stand@shrug@1m_1f', 'showphone shrug'],
  ['showphone_sit_laugh', 'hangouts@prototype@show_phone@sit@laugh@1m_1f', 'showphone sitting laugh'], ['showphone_sit_point', 'hangouts@prototype@show_phone@sit@point@1m_1f', 'showphone sitting point'],
  ['give_money', 'homeless@give_to_homeless@genuine@1m_1f', 'givemoney'], ['give_money_proud', 'homeless@give_to_homeless@self_righteous', 'givemoney proud'], ['give_money_toss', 'homeless@give_to_homeless@toss', 'givemoney throwing'],
  ['buy_can', `${OLD}shop@purchase_counter@can@stand@1m_1f`, 'purchase can'], ['buy_cigarettes', `${OLD}shop@purchase_counter@cig-pack@stand@1m_1f`, 'purchase cigarette'],
  ['give_coffee', `${OLD}give_coffee@bench@sit@1f_1m`, 'givecoffee bench'], ['ask_cigarette', `${OLD}bum_smoke@swag@stand@1m_1f`, 'askcigarette'], ['suncream_someone', `${TWO}sunscreen@spray@1f_1m`, 'applysuntanlotion someone'],
]) pair(name, 'greet/together', dict, words);
for (const [name, who, w] of [['couple_selfie', '1m_1f', ''], ['couple_selfie_women', '2_female', ' women'], ['couple_selfie_men', '2_male', ' men']]) pair(name, 'greet/couple', `party@couples_taking_selfies@${who}`, `couple selfie${w}`);
for (const i of ['01', '02', '03', '04']) {
  add('couple_lean_a', 'greet/couple', `${EVENT}${TWO}couples@tame@stand_lean`, `stand_lean_var_${i}_loop`, 'couple lean persona');
  add('couple_lean_b', 'greet/couple', `${EVENT}${TWO}couples@tame@stand_lean`, `stand_lean_var_${i}_loop_ped_01`, 'couple lean personb');
}
pair('sobriety_test', 'work/other', 'vehicle@police_pulled_over@sobriety_test@walk_and_turn', 'sobriety', 10);
pair('sobriety_free', 'work/other', 'vehicle@police_pulled_over@sobriety_test@free_to_go@1f_1m', 'sobriety freetogo');
pair('spotter', 'workout/machine', 'workout@benchpress@spotter@normal_1m_g', 'benchpress spotter', 0, 'action_normal_1m_g');
pair('dance_duo', 'dance', 'influencer@video_duo@1m_1f', 'duo', 0);
pair('dance_snake', 'dance', 'influencer@video_duo@snake-dance@1f_1m', 'duo snake', 0);
// Someone alone.
const solo = (name, group, dict, clip, words, once) => add(name, group, EVENT + dict, clip, words, once);
for (const i of '012') solo('dance_group', 'dance', 'influencer@group_dance', `action_ped_0${i}`, 'group');
const BAR = 'scripted@businesses@bar@bartender@keep_busy@generic_actions_';
for (const [group, d, c, name, w] of [
  ['dance', 'f@pos', 'pos_dance_low', 'dance_bartender_low', 'bartender low'], ['dance', 'f@pos', 'pos_dance_high', 'dance_bartender_high', 'bartender high'], ['dance', 'm@pos', 'pos_dance_low', 'dance_bartender_low', 'bartender low'], ['dance', 'm@pos', 'pos_dance_spin', 'dance_bartender_spin', 'bartender spin'],
  ['attitude', 'f@arm_crossed', 'arm_crossed_enjoy_performance', 'enjoy_show', 'armscrossed enjoy'], ['attitude', 'f@arm_crossed', 'arm_crossed_notliking', 'dislike_show', 'armscrossed dislike'],
  ['work/shop', '{s}@lean', 'lean_base', 'bartender_lean', 'bartender lean'], ['work/shop', 'f@lean', 'lean_polishing_glass', 'bartender_glass', 'bartender glass clean'], ['work/shop', 'f@lean', 'lean_taking_sip', 'bartender_sip', 'bartender drink'],
  ['work/shop', 'f@lean', 'lean_texting', 'bartender_phone', 'bartender cellphone'], ['work/shop', 'f@lean', 'lean_checking_inventory', 'bartender_inventory', 'bartender inventory'], ['work/shop', 'f@mini_fridge', 'mini_fridge_shelf_inspect', 'bartender_fridge', 'bartender fridge'],
  ['work/shop', '{s}@pos', 'pos_base', 'bartender_till', 'bartender cashregister'], ['work/shop', '{s}@pos', 'pos_check_machine', 'bartender_till_check', 'bartender cashregister inspect'],
]) add(name, group, BAR + d, `${c}_ped_00`, w);
for (const p of ['chill', 'flex', 'trendy']) for (const who of ['1m_1f', '1f_1m']) solo(`pose_${p}`, 'phone/pose', `influencer@prototype@pose_for_photo@${p}@stand@${who}@{sex}_1`, 'action', `pose ${p}`);
for (const [d, name, w] of [['generic@stand@1f_1m', 'pose_tourist', 'pose tourist'], ['stand@1m_1f', 'pose_tourist', 'pose tourist'], ['hold-monument@stand@1f_1m', 'pose_monument', 'pose monument']]) solo(name, 'phone/pose', `tourist@prototype@pose_for_photo@${d}@{sex}_1`, 'action', w);
for (const [c, w] of [['generic_happy', 'happy'], ['generic_unhappy', 'annoyed']]) for (const i of '01') solo(`pose_tourist_${w}`, 'phone/pose', 'ped@tourist@pose_for_photo', `${c}_ped_0${i}`, `pose tourist ${w}`);
for (const [c, w] of [['hiphop_v2', 'hiphop'], ['hiphop_v3', 'hiphop'], ['influencer', 'influencer'], ['upscale_v2', 'elegant']]) for (const i of '01') solo(`pose_${w}`, 'phone/pose', 'pose_for_photo@solo@1m1f', `photo_solo_1m1f_${c}_ped_0${i}`, `pose ${w}`);
for (const [d, c, name, w] of [['1m2f', 'friends_01', 'pose_friends', 'pose friends'], ['1f2m', 'friends_02', 'pose_friends', 'pose friends'], ['1m2f', 'hiphop_01', 'pose_friends_hiphop', 'pose friends hiphop'], ['1m2f', 'party_01', 'pose_friends_party', 'pose friends party'], ['1f2m', 'party_02', 'pose_friends_party', 'pose friends party']])
  for (const i of '012') solo(name, 'phone/pose', `pose_for_photo@pair@${d}`, `loop_${c}_${d}_ped_0${i}`, w);
for (const [d, name, w] of [['chair@head-tilt@sit@m', 'chair', 'chair'], ['chair@trendy@sit@f', 'chair', 'chair'], ['ground@chill@sit@m', 'sit', 'sitting'], ['ground@head-tilt@sit@f', 'sit', 'sitting'], ['ledge@cool@sit@m', 'ledge', 'ledge'], ['ledge@trendy@sit@f', 'ledge', 'ledge']])
  solo(`selfie_${name}`, 'phone/selfie', `ped_selfie@elaborate@${d}`, 'action_selfie_ped_00', `selfie ${w}`);
for (const [d, name, w] of [['elaborate@beachchair@chill@laying@f', 'beachchair', 'beachchair'], ['elaborate@beachchair@suave@laying@m', 'beachchair', 'beachchair'], ['regular@ground@laying_back@{s}', 'lie', 'onback'], ['regular@ground@laying_left@f', 'lie_left', 'onleft']])
  solo(`selfie_${name}`, 'phone/selfie', `selfie@${d}`, 'action_ped_00', `selfie ${w}`);
for (const i of '01') solo('selfie_mirror', 'phone/selfie', 'selfie@mirror@2f', `2f_action_ped_0${i}`, 'selfie mirror');
for (const [d, name, w] of [['horz_phone@horz_pano@slow', 'film_view', 'filming'], ['vert_phone@horz_pano@slow', 'film_view', 'filming'], ['horz_phone@vert_pano@fast', 'film_up', 'filming upward']]) solo(name, 'phone', `tourist@prototype@panorama_video@${d}@m`, 'action', w);
for (const [group, d, c, name, w, once] of [
  ['workout', 'workout@bodybuilder@flexing@stand@f', 'action_ped_00', 'flex', 'flex'], ['workout', 'workout@crunches_loud@normal@{s}', 'action_normal_{s}_ped_00', 'situps_loud', 'situps loud'],
  ['workout', 'workout@pushups@loud@normal@f', 'action_normal_f_ped_01', 'pushups_loud', 'pushups loud'], ['workout', 'workout@pushups@loud@improper@m', 'action_improper_m_ped_00', 'pushups_clumsy', 'pushups cringe'],
  ['workout', 'workout@stretching@improper@no_bench@f', 'action_improper_f_ped_00', 'stretch_clumsy', 'stretch cringe'], ['workout', 'workout@stretching@improper@no_bench@m', 'action_improper_m_ped_01', 'stretch_clumsy', 'stretch cringe'],
  ['workout', 'workout@stretching@proper@front_bench@f', 'action_proper_frontbench_f_ped_00', 'stretch_bench', 'stretch bench'], ['workout', 'workout@stretching@proper@front_bench@m', 'action_proper_frontbench_m_ped_01', 'stretch_bench', 'stretch bench'],
  ['workout', 'group@stretching@leg_stretch@2m_2f', 'leg_stretch_ped_00', 'stretch_legs', 'stretch legs'], ['workout', 'group@stretching@leg_stretch@2m_2f', 'leg_stretch_ped_01', 'stretch_legs', 'stretch legs'],
  ['workout', 'group@stretching@windmill@2m_2f', 'action_windmill_2m_2f_ped_00', 'stretch_windmill', 'stretch windmill'], ['workout', 'group@stretching@windmill@2m_2f', 'action_windmill_2m_2f_ped_01', 'stretch_windmill', 'stretch windmill'],
  ['workout/machine', 'workout@pullups@loud@normal@stand@f', 'action_normal_ped_00', 'pullups_loud', 'pullupbar loud'], ['workout/machine', 'workout@pullups@loud@normal@stand@m', 'action_normal_ped_01', 'pullups_loud', 'pullupbar loud'],
  ['work/other', 'work_crews@sign_spinner@proficient@g', 'action_proficient_g_ped_00', 'sign_spinner', 'signspinner'], ['work/other', 'vehicle@direct_vehicle', 'action_direct_ped_00', 'direct_traffic', 'traffic'],
  ['work/clean', 'ped_pool@maintenance@skimming_g', 'action_skimming_g_ped_00', 'clean_pool', 'clean pool'], ['work/clean', 'homeless@transhcan_find_recycling', 'ped_00_action_can', 'bin_search', 'garbage rummage'],
  ['use/things', 'count_cash@table@f', 'left_action_01_ped_00', 'money_count_table', 'money count table'],
  ['use/things', 'ped@rage_machine@vending@drink_g', 'action_drink_g_ped_00', 'vending_rage', 'vendingmachine angry'], ['use/things', 'ped@rage_machine@vending@snack_g', 'action_snack_g_ped_00', 'vending_rage', 'vendingmachine angry'],
  ['use/things', 'rage_machine@atm@card_back@g', 'action_ped_00', 'atm_rage', 'atm angry'], ['use/things', 'rage_machine@atm@no_card@g', 'action_ped_00', 'atm_rage', 'atm angry'],
  ['use/things', 'homeless@prototype@check_change_payphone@find_something@static@m', 'action', 'payphone_search', 'payphone rummage'], ['use/things', 'homeless@prototype@check_change_payphone@find_nothing@static@m', 'action', 'payphone_search', 'payphone rummage'],
  ['ground', 'strange_meditation@strange@f', 'action_strange_ped_00', 'meditate_strange', 'meditate strange'], ['ground', 'strange_meditation@strange@m', 'action_strange_ped_01', 'meditate_strange', 'meditate strange'],
  ['hurt/ill', 'sore_joints@stand_g', 'action_stand_g_ped_00', 'sore_joints', 'sore'], ['hurt/ill', 'ped@tweaker@street_rolling', 'loop_ped_00', 'roll_ground', 'ground rolling'], ['hurt/ill', 'ped@vomit@2g', 'action_vomit_ground_ped_01', 'vomit_ground', 'vomit ground'],
  ['attitude', 'step_in@annoyed@g', 'action_annoyed_g_ped_00', 'dirty_shoe', 'dirtyshoe'], ['attitude', 'ped@door_bang@menacing_g', 'action_menacing_g_ped_00', 'bang_door', 'door angry'],
  ['attitude', 'eavesdrop@peeping', 'loop_ped_00', 'eavesdrop', 'eavesdrop'], ['attitude', 'check_hair_mirror@stand@f', 'action_ped_00', 'mirror_hair', 'mirror hair'],
  ['attitude', 'bored_youth@prototype@paint_pen_tagging@squatting@m', 'action', 'paint_tag', 'tagging'], ['attitude', 'bored_youth@prototype@throwing_rocks_at_train@low-energy@m', 'action', 'throw_stone', 'stone throwing', 6],
  ['attitude', 'party@bottle_throw@generic@throw_fwd_med@m', 'action_ped_00_drink', 'throw_bottle', 'bottle throwing', 6], ['attitude', 'party@bottle_throw@depressed@toss_fwd_close@m', 'action_ped_00_drink', 'throw_bottle_down', 'bottle throwing depressed', 6],
  ['attitude', 'party@prototype@bottle_throw@drunk@throw_bkwd@m', 'action_ped_00_drink', 'throw_bottle_back', 'bottle throwing behind', 6], ['attitude', 'party@prototype@bottle_throw@drunk@smash@m', 'action_ped_00_drink', 'smash_bottle', 'bottle smash', 6],
  ['attitude', 'gang@prototype@guard_wakeup@look_kick_awake@waker@m', 'action', 'wake_someone', 'wakeup someone', 8], ['attitude', 'gang@prototype@guard_wakeup@wave_yell_awake@waker@m', 'action', 'wake_someone', 'wakeup someone', 8],
  ['attitude', 'gang@prototype@guard_wakeup@look_kick_awake@sleeper@m', 'action', 'woken_up', 'wakeup', 8], ['attitude', 'gang@prototype@guard_wakeup@wave_yell_awake@sleeper@m', 'action', 'woken_up', 'wakeup', 8],
  ['lean', 'break@smoke_lean_railing', 'action_casual_g_ped_00', 'lean_railing_smoke_casual', 'railing smoke casual'], ['lean', 'break@smoke_lean_railing', 'action_nervous_g_ped_00', 'lean_railing_smoke_nervous', 'railing smoke tweak'],
  ['smoke/eat', 'homeless@prototype@fastfood_eat_trash@stand@{s}', 'action_ped_00', 'eat_leftovers', 'eat leftovers'], ['smoke/eat', 'fastfood@gross_eating@laying_gross_eating', 'loop_ped_00', 'eat_lying', 'eat onback'],
  ['smoke/drink', 'party@prototype@shotgun_beer@wipe_mouth@m', 'action_ped_00', 'shotgun_beer', 'can shotgun', 8], ['smoke/drink', 'party@prototype@shotgun_beer@yeah_bro@m', 'action_ped_00', 'shotgun_beer', 'can shotgun', 8],
  ['smoke/drink', 'party@prototype@shotgun_beer@sick_after@m', 'action_ped_00', 'shotgun_beer_ill', 'can shotgun ill', 8],
]) solo(name, group, d, c, w, once);

// ------------------------------------------------------------------ the parts of the big groups
const PART = {
  attitude: r => (/browse|glasscase|look|search|admire|mirror|eavesdrop/.test(r.name) ? 'look' : 'pose'),
  seat(r) {
    const n = r.place.replace(/^~/, '').replace(/^lite@/, '');
    return /^sit@(office|chair@atdesk)/.test(n) ? 'office' : /attable|picnic|ontable/.test(n) ? 'table' : (n.match(/^sit@(chair|bench|barstool|sofa|ledge)(@|:|$)/)?.[1] ?? (/armchair|muskoka/.test(n) ? 'armchair' : 'other'));
  },
  lean: r => (/_wall/.test(r.name) ? 'wall' : /_railing/.test(r.name) ? 'railing' : /_bar_|_counter/.test(r.name) ? 'bar' : 'other'),
  ground: r => (/curb|steps/.test(r.name) ? 'steps' : /backonwall/.test(r.name) ? 'wall' : 'ground'),
  lying: r => (/beachchair|cabanabed/.test(r.name) ? 'beach' : /sofa|bench|steps|onhood/.test(r.name) ? 'furniture' : 'ground'),
  dance: r => r.name.match(/^dance_(hiphop|latin|rock|techno)/)?.[1] ?? 'other',
  smoke: r => (/smoke/.test(r.name) ? 'smoke' : 'drink'),
  phone: r => (/selfie/.test(r.name) ? 'selfie' : 'phone'),
  workout: () => 'free',
  work: r => (/clean|mop|sweep|driveway/.test(r.name) ? 'clean' : /hedge|lawn|leafblower|rake|trash/.test(r.name) ? 'garden' : /drill|hammer/.test(r.name) ? 'build' : /undercarriage/.test(r.name) ? 'car' : /shopkeeper|counter|chop/.test(r.name) ? 'shop' : /scan/.test(r.name) ? 'carry' : 'other'),
};
const ORDER = ['attitude', 'talk', 'greet', 'dance', 'ground', 'lying', 'kneel', 'seat', 'lean', 'smoke', 'phone', 'use', 'workout', 'sport', 'work', 'hurt', 'fear'];
for (const r of rows) if (PART[r.group]) r.group += `/${PART[r.group](r)}`;
const sortable = name => name.replace(/\d+$/, n => n.padStart(3, '0'));
const less = (a, b) => (a < b ? -1 : a > b ? 1 : 0);
rows.sort((a, b) => ORDER.indexOf(a.group.split('/')[0]) - ORDER.indexOf(b.group.split('/')[0]) || less(a.group, b.group) || less(sortable(a.name), sortable(b.name)));

// ------------------------------------------------------------------ every word, in both languages
const tail = source.slice(source.indexOf('EmoteWords = {')), missing = new Set();
for (const lang of ['en', 'fr']) {
  const part = new RegExp(`^\\t${lang} = \\{\\n([\\s\\S]*?)^\\t\\},`, 'm').exec(tail)[1];
  const known = new Set([...part.matchAll(/^\t\t(\w+) = /gm)].map(m => m[1]));
  for (const r of rows) for (const w of r.words.split(' ')) if (w && !known.has(w)) missing.add(w);
}
const count = {};
for (const r of rows) count[r.group] = (count[r.group] || 0) + 1;
console.log(`${clips.size} dictionaries read, ${rows.length} gestures\n${Object.entries(count).map(([g, n]) => `  ${g} ${n}`).join('\n')}`);
if (missing.size) { console.error(`These words are not in EmoteWords, in both languages:\n${[...missing].sort().join(' ')}`); process.exit(1); }
const text = rows.map(r => `\t{ "${r.name}", "${r.group}", "${r.place}", "${r.words}"${r.sex || r.once ? `, "${r.sex}"` : ''}${r.once ? `, ${r.once}` : ''} },\n`).join('');
writeFileSync(FILE, source.slice(0, at) + text + source.slice(end));
