/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The client scripts of the core and of the chat, run by the plain Luau program with a stand-in for the
// game: what they show, send and survive. `LUAU=path/to/luau node tests/client.test.mjs`
import { readFileSync, writeFileSync, mkdtempSync, rmSync, readdirSync, existsSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { spawnSync } from 'node:child_process';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const luau = process.env.LUAU;
if (!luau) { console.error('Set LUAU to the luau program (github.com/luau-lang/luau/releases).'); process.exit(2); }
// Each file is a function of its own: their locals stay apart, their globals don't.
// `settings`: what an owner would write in config.luau.
function load(resource, only, settings = '') {
  const folder = join(root, 'resources', resource);
  const manifest = readFileSync(join(folder, 'resource.toml'), 'utf8');
  const scripts = only ?? manifest.match(/client_scripts = \[([^\]]*)\]/)[1].match(/"[^"]+"/g).map(s => s.slice(1, -1));
  return scripts.map(f => `do local run = function(...)\n${readFileSync(join(folder, f), 'utf8')}\n${f === 'config.luau' ? settings : ''}\nend run() end`).join('\n');
}
const dir = mkdtempSync(join(tmpdir(), 'xelclient-'));
let bad = 0;
// The client script the documentation gives for a loading screen of one's own: its names of the page's functions
// are the test's, as they would be another resource's.
const page = readFileSync(join(root, 'docs/addons/xel_loading.md'), 'utf8').replace(/\r/g, '');
const example = `function EXAMPLE(SetNuiFocus, IsNuiFocused, SendNUIMessage, RegisterNUICallback, SetNuiVisible, SetNuiRect, call)\n${page.match(/```lua\n-- client\.luau\n([\s\S]*?)```/)[1]}\nend`;
for (const [head, cases, resource, only, settings, extra = ''] of [
  ['ACTS = true', 'client_cases.luau', 'xel_core', undefined, '', `function VIEW()\n${readFileSync(join(root, 'resources/xel_core/client/view.luau'), 'utf8')}\nend`], ['NO_PAGE = true', 'client_text_cases.luau', 'xel_core'],
  ['ACTS = true TINT = true', 'client_cases.luau', 'xel_core', undefined, '', `function VIEW()\n${readFileSync(join(root, 'resources/xel_core/client/view.luau'), 'utf8')}\nend`],
  ['', 'dev_panel_cases.luau', 'xel_dev'],
  ['', 'chat_cases.luau', 'xel_chat'], ['', 'character_cases.luau', 'xel_character', ['looks.luau', 'street_m.luau', 'street_f.luau', 'gear.luau', 'kit.luau', 'tattoos.luau', 'sheets.luau', 'pieces.luau', 'fit.luau']],
  ['', 'scene_cases.luau', 'xel_core'], ['NEWER = true', 'scene_cases.luau', 'xel_core'],
  ['', 'wreck_cases.luau', 'xel_core'],
  ['', 'street_cases.luau', 'xel_character'], ['NEWER = true', 'street_cases.luau', 'xel_character'],
  ['', 'loading_cases.luau', 'xel_loading', undefined, 'Config.show, Config.video, Config.music, Config.loadingLine = "both", "", "", nil if NOTHING then Config.logo = "" elseif not DEFAULT then Config.video, Config.music = "media/clip.webm", "media/song.ogg" end if SHOW then Config.show, Config.waves = SHOW, false end for k, v in LOOK or {} do Config[k] = v end'],
  ['PART = 2', 'part_cases.luau', 'xel_loading', ['part/client.luau']],
  ['', 'landmarks_cases.luau', 'xel_landmarks'], ['NEWER = true', 'landmarks_cases.luau', 'xel_landmarks'],
  ['PINNED = true', 'landmarks_cases.luau', 'xel_landmarks', undefined, 'Config.always, Config.kinds.fuel.always, Config.kinds.customs.always = 1, "all", "all"'],
  ['PINNED = true NEWER = true', 'landmarks_cases.luau', 'xel_landmarks', undefined, 'Config.always, Config.kinds.fuel.always, Config.kinds.customs.always = 1, "all", "all"'],
  ['', 'phone_cases.luau', 'xel_banking'], ['OLD = true', 'phone_cases.luau', 'xel_banking'],
  ['', 'machine_cases.luau', 'xel_banking'], ['OLD = true', 'machine_cases.luau', 'xel_banking'],
  ['', 'bills_phone_cases.luau', 'xel_bills'], ['OLD = true', 'bills_phone_cases.luau', 'xel_bills'],
  ['', 'gunparts_cases.luau', 'xel_gunparts'], ['OLD = true', 'gunparts_cases.luau', 'xel_gunparts'],
  ['', 'phone_apps_cases.luau', 'xel_phone'], ['', 'phone_network_cases.luau', 'xel_phone'], ['', 'phone_home_cases.luau', 'xel_phone'], ['', 'phone_messages_cases.luau', 'xel_phone'], ['', 'phone_pocket_cases.luau', 'xel_phone'], ['OLD = true', 'phone_apps_cases.luau', 'xel_phone'],
  ['', 'phone_escape_cases.luau', 'xel_phone', ['escape.luau']],
  ['', 'decor_cases.luau', 'xel_decor'],
  ['', 'housing_cases.luau', 'xel_housing', ['pieces.luau', 'client.luau', 'decorate.luau']],
  ['', 'screen_cases.luau', 'xel_core', undefined, '', example],
  ['', 'farm_cases.luau', 'xel_farm'],
  ['', 'robbery_cases.luau', 'xel_robbery'], ['MENUS = true', 'robbery_cases.luau', 'xel_robbery'], ['ACTS = true', 'robbery_cases.luau', 'xel_robbery'],
  ['', 'carry_cases.luau', 'xel_carry'], ['OLD = true', 'carry_cases.luau', 'xel_carry'],
  ['', 'emotes_cases.luau', 'xel_emotes'], ['OLD = true', 'emotes_cases.luau', 'xel_emotes'],
  ['', 'seats_cases.luau', 'xel_jobs'],
  ['', 'cuffs_cases.luau', 'xel_jobs'], ['OLD = true', 'cuffs_cases.luau', 'xel_jobs'],
  ['', 'alerts_cases.luau', 'xel_jobs'],
  ['TARGET = true', 'interaction_cases.luau', 'xel_core'], ['TARGET = true MENUS = true', 'interaction_cases.luau', 'xel_core'],
  ['', 'interaction_cases.luau', 'xel_core'],
  ['', 'passers_cases.luau', 'xel_core'], ['OLD = true', 'passers_cases.luau', 'xel_core'],
  ['GAME = true', 'gamemenu_cases.luau', 'xel_core'], ['GAME = true OFF = true', 'gamemenu_cases.luau', 'xel_core'], ['', 'gamemenu_cases.luau', 'xel_core'],
  ['', 'zones_cases.luau', 'xel_core'],
  ['', 'grow_use_cases.luau', 'xel_grow'],
  ['', 'passers_sale_cases.luau', 'xel_grow'], ['OLD = true', 'passers_sale_cases.luau', 'xel_grow'],
  ['', 'trunk_cases.luau', 'xel_trunk'], ['OLD = true', 'trunk_cases.luau', 'xel_trunk'],
  ['', 'sdk_cases.luau', 'xel_core', ['sdk/xel.luau']],
  ['', 'images_cases.luau', 'xel_core', undefined, '', `function IMAGES(env)\nlocal GetCurrentResourceName, LoadResourceFile, exports, CreateThread, Wait = env.GetCurrentResourceName, env.LoadResourceFile, env.exports, env.CreateThread, env.Wait\n${readFileSync(join(root, 'resources/xel_images/client.lua'), 'utf8')}\nend`],
  ['', 'gamerows_cases.luau', 'xel_core', ['sdk/xel.luau']], ['OLD = true', 'gamerows_cases.luau', 'xel_core', ['sdk/xel.luau']],
  ['', 'repair_cases.luau', 'xel_repair'], ['OLD = true', 'repair_cases.luau', 'xel_repair'],
]) {
  const file = join(dir, cases);
  writeFileSync(file, [head, readFileSync(join(root, 'tests/client_host.luau'), 'utf8'), `resource = ${JSON.stringify(resource)}`, 'function LOAD()', load(resource, only, settings), 'end', extra, readFileSync(join(root, 'tests', cases), 'utf8')].join('\n'));
  const r = spawnSync(luau, [file], { encoding: 'utf8' });
  process.stdout.write(r.stdout);
  process.stderr.write(r.stderr);
  if (r.status || !/ 0 failed/.test(r.stdout)) bad++;
}
// Hunger and thirst: a half of the server and one of the game, with a small stand-in of their own.
{
  const file = join(dir, 'needs.luau'), text = f => readFileSync(join(root, f), 'utf8');
  writeFileSync(file, `function CONFIG()\n${text('resources/xel_core/config/config.luau')}\nend\nfunction LIFE()\n${text('resources/xel_core/server/life.luau')}\nend\nfunction VITALS()\n${text('resources/xel_vitals/client.lua')}\nend\n${text('tests/needs_cases.luau')}`);
  const r = spawnSync(luau, [file], { encoding: 'utf8' });
  process.stdout.write(r.stdout); process.stderr.write(r.stderr);
  if (r.status || !/ 0 failed/.test(r.stdout)) bad++;
}
// Teeth, vests, belts, badges and bags: the server half of the character screen, with a small stand-in of the core.
{
  const file = join(dir, 'gear.luau'), text = f => readFileSync(join(root, 'resources/xel_character', f), 'utf8');
  const part = f => `do local run = function(...)\n${text(f)}\nend run() end`;
  writeFileSync(file, `function SERVER(change)\n${part('config.luau')}\nchange()\n${['looks', 'street_m', 'street_f', 'gear', 'kit', 'tattoos', 'pieces', 'wardrobe', 'vest', 'outfits', 'server'].map(f => part(`${f}.luau`)).join('\n')}\nend\n${readFileSync(join(root, 'tests/gear_cases.luau'), 'utf8')}`);
  const r = spawnSync(luau, [file], { encoding: 'utf8' });
  process.stdout.write(r.stdout); process.stderr.write(r.stderr);
  if (r.status || !/ 0 failed/.test(r.stdout)) bad++;
}
// The fish held up, with a small stand-in of the game.
{
  const file = join(dir, 'catch.luau'), text = f => readFileSync(join(root, f), 'utf8');
  writeFileSync(file, `function CATCH()\n${text('resources/xel_catch/client.lua')}\nend\n${text('tests/catch_cases.luau')}`);
  const r = spawnSync(luau, [file], { encoding: 'utf8' });
  process.stdout.write(r.stdout); process.stderr.write(r.stderr);
  if (r.status || !/ 0 failed/.test(r.stdout)) bad++;
}
// The prompt at a cash machine, with a small stand-in of the game.
{
  const file = join(dir, 'cash_machine.luau'), text = f => readFileSync(join(root, f), 'utf8');
  writeFileSync(file, `function CLIENT()\n${text('resources/xel_banking/client.luau')}\nend\n${text('tests/cash_machine_cases.luau')}`);
  const r = spawnSync(luau, [file], { encoding: 'utf8' });
  process.stdout.write(r.stdout); process.stderr.write(r.stderr);
  if (r.status || !/ 0 failed/.test(r.stdout)) bad++;
}
// What is behind the wheel: with the game's own blur, without it, and with neither.
for (const [takes, photos] of [['true', true], ['false', true], ['false', false], ['nil', true]]) {
  const file = join(dir, 'glass.luau'), text = f => readFileSync(join(root, f), 'utf8');
  writeFileSync(file, `local TAKES, PHOTOS = ${takes}, ${photos}\nfunction CLIENT()\n${text('resources/xel_core/client/glass.luau')}\nend\n${text('tests/glass_cases.luau')}`);
  const r = spawnSync(luau, [file], { encoding: 'utf8' });
  process.stdout.write(r.stdout); process.stderr.write(r.stderr);
  if (r.status || !/ 0 failed/.test(r.stdout)) bad++;
}
// The wheel's key, the inventory's and the controller's stick, with a small stand-in of the game.
{
  const file = join(dir, 'wheel.luau'), text = f => readFileSync(join(root, 'resources/xel_wheel', f), 'utf8');
  writeFileSync(file, `function CLIENT()\n${text('config.luau')}\n${text('stats.luau')}\n${text('client.luau')}\nend\n${readFileSync(join(root, 'tests/wheel_cases.luau'), 'utf8')}`);
  const r = spawnSync(luau, [file], { encoding: 'utf8' });
  process.stdout.write(r.stdout); process.stderr.write(r.stderr);
  if (r.status || !/ 0 failed/.test(r.stdout)) bad++;
}
// The bag on the back and the badge: the server half of xel_character, with a small stand-in of its own. Anyone may wear a badge here.
{
  const file = join(dir, 'back.luau');
  writeFileSync(file, `function LOAD()\n${load('xel_character', ['config.luau'])}\nConfig.police = true\n${load('xel_character', ['looks.luau', 'street_m.luau', 'street_f.luau', 'gear.luau', 'kit.luau', 'tattoos.luau', 'pieces.luau', 'wardrobe.luau', 'vest.luau', 'outfits.luau', 'server.luau'])}\nend\n${readFileSync(join(root, 'tests/character_back_cases.luau'), 'utf8')}`);
  const r = spawnSync(luau, [file], { encoding: 'utf8' });
  process.stdout.write(r.stdout); process.stderr.write(r.stderr);
  if (r.status || !/ 0 failed/.test(r.stdout)) bad++;
}
// Accessories as things in the pockets: the same, with a small stand-in of the core.
{
  const file = join(dir, 'wardrobe.luau');
  writeFileSync(file, `function LOAD()\n${load('xel_character', ['config.luau'])}\n${load('xel_character', ['looks.luau', 'street_m.luau', 'street_f.luau', 'gear.luau', 'kit.luau', 'tattoos.luau', 'pieces.luau', 'wardrobe.luau', 'vest.luau', 'outfits.luau', 'server.luau'])}\nend\n${readFileSync(join(root, 'tests/wardrobe_cases.luau'), 'utf8')}`);
  const r = spawnSync(luau, [file], { encoding: 'utf8' });
  process.stdout.write(r.stdout); process.stderr.write(r.stderr);
  if (r.status || !/ 0 failed/.test(r.stdout)) bad++;
}
// The armour of a bulletproof vest: the half in the game.
{
  const file = join(dir, 'vest.luau');
  writeFileSync(file, `function LOAD()\n${load('xel_character', ['armour.luau'])}\nend\n${readFileSync(join(root, 'tests/vest_cases.luau'), 'utf8')}`);
  const r = spawnSync(luau, [file], { encoding: 'utf8' });
  process.stdout.write(r.stdout); process.stderr.write(r.stderr);
  if (r.status || !/ 0 failed/.test(r.stdout)) bad++;
}
// One accessory on or off a body that stays.
{
  const file = join(dir, 'fit.luau');
  writeFileSync(file, `function LOAD()\n${load('xel_character', ['config.luau'])}\n${load('xel_character', ['looks.luau', 'street_m.luau', 'street_f.luau', 'gear.luau', 'kit.luau', 'tattoos.luau', 'pieces.luau', 'fit.luau'])}\nend\n${readFileSync(join(root, 'tests/fit_cases.luau'), 'utf8')}`);
  const r = spawnSync(luau, [file], { encoding: 'utf8' });
  process.stdout.write(r.stdout); process.stderr.write(r.stderr);
  if (r.status || !/ 0 failed/.test(r.stdout)) bad++;
}
// Decors and own icons: the server halves of the core and of xel_decor, with a small stand-in of their own.
{
  const file = join(dir, 'decor_server.luau'), text = f => readFileSync(join(root, f), 'utf8'), decor = 'resources/xel_decor';
  const luauOf = v => Array.isArray(v) ? `{${v.map(luauOf).join(', ')}}` : v && typeof v === 'object' ? `{${Object.entries(v).map(([k, x]) => `[${JSON.stringify(k)}] = ${luauOf(x)}`).join(', ')}}` : JSON.stringify(v);
  const listed = text(`${decor}/resource.toml`).match(/^maps = \[([^\]]*)\]/m)[1].match(/"[^"]+"/g).map(f => f.slice(1, -1));
  const files = Object.fromEntries(listed.map(f => [f, JSON.parse(text(`${decor}/${f}`))]));
  writeFileSync(file, `FILES = ${luauOf(files)}\nfunction BLIPS()\n${text('resources/xel_core/server/blips.luau')}\nend\nfunction PLACES()\n${text('resources/xel_core/server/places.luau')}\nend\n`
    + `function DECOR()\n${text(`${decor}/config.luau`)}\nfor k, v in EXTRA or {} do Config.decors[k] = v end\n${text(`${decor}/server.luau`)}\nend\n${text('tests/decor_server_cases.luau')}`);
  const r = spawnSync(luau, [file], { encoding: 'utf8' });
  process.stdout.write(r.stdout); process.stderr.write(r.stderr);
  if (r.status || !/ 0 failed/.test(r.stdout)) bad++;
}
// The logo and the look for newer versions, with a stand-in for GitHub.
{
  const file = join(dir, 'versions.luau'), text = f => readFileSync(join(root, f), 'utf8');
  writeFileSync(file, `function VERSIONS()\n${text('resources/xel_core/server/versions.luau')}\nend\nfunction BANNER()\n${text('resources/xel_core/banner.luau')}\nend\n${text('tests/versions_cases.luau')}`);
  const r = spawnSync(luau, [file], { encoding: 'utf8' });
  process.stdout.write(r.stdout); process.stderr.write(r.stderr);
  if (r.status || !/ 0 failed/.test(r.stdout)) bad++;
}
// What the platform lacks, in words.
{
  const file = join(dir, 'platform.luau'), text = f => readFileSync(join(root, f), 'utf8');
  writeFileSync(file, `function PLATFORM()\n${text('resources/xel_core/platform.luau')}\nend\n${text('tests/platform_cases.luau')}`);
  const r = spawnSync(luau, [file], { encoding: 'utf8' });
  process.stdout.write(r.stdout); process.stderr.write(r.stderr);
  if (r.status || !/ 0 failed/.test(r.stdout)) bad++;
}
// The rounds of a gun, with a small stand-in of their own.
{
  const file = join(dir, 'rounds.luau'), text = f => readFileSync(join(root, f), 'utf8');
  writeFileSync(file, `function ROUNDS()\n${text('resources/xel_core/client/rounds.luau')}\nend\n${text('tests/rounds_cases.luau')}`);
  const r = spawnSync(luau, [file], { encoding: 'utf8' });
  process.stdout.write(r.stdout); process.stderr.write(r.stderr);
  if (r.status || !/ 0 failed/.test(r.stdout)) bad++;
}
// What the game takes after a death or an arrest.
{
  const file = join(dir, 'bill.luau'), text = f => readFileSync(join(root, f), 'utf8');
  writeFileSync(file, `function BILL()\n${text('resources/xel_core/client/bill.luau')}\nend\n${text('tests/bill_cases.luau')}`);
  const r = spawnSync(luau, [file], { encoding: 'utf8' });
  process.stdout.write(r.stdout); process.stderr.write(r.stderr);
  if (r.status || !/ 0 failed/.test(r.stdout)) bad++;
}
// At a counter of the game's gun shops, the same way.
for (const head of ['', 'OLD = true\n']) {
  const file = join(dir, 'counter.luau'), text = f => readFileSync(join(root, f), 'utf8');
  writeFileSync(file, `${head}function COUNTER()\n${text('resources/xel_core/client/counter.luau')}\nend\n${text('tests/counter_cases.luau')}`);
  const r = spawnSync(luau, [file], { encoding: 'utf8' });
  process.stdout.write(r.stdout); process.stderr.write(r.stderr);
  if (r.status || !/ 0 failed/.test(r.stdout)) bad++;
}
// The sheets of xel_tattoos are pictures, and there is one for each tattoo of xel_character's list.
{
  const list = readFileSync(join(root, 'resources/xel_character/tattoos.luau'), 'utf8'), folder = join(root, 'resources/xel_tattoos/pictures');
  const parts = [...list.matchAll(/^\t\t(tattoo\w+) = \{(.*)\},\r?$/gm)].map(m => [m[1], m[2].match(/"[0-9a-f]{8}"/g).length]);
  const wrong = parts.filter(([part, count]) => {
    const m = readFileSync(join(folder, `${part}.luau`), 'utf8').match(/^Sheets\.(\w+) = \{ cols = 10, rows = (\d+), count = (\d+), picture = "([\w+/=]+)" \}/m);
    return !m || m[1] !== part || Number(m[2]) !== Math.ceil(count / 10) || Number(m[3]) !== count || Buffer.from(m[4], 'base64').toString('latin1', 4, 12) !== 'ftypavif';
  });
  const ok = parts.length === readdirSync(folder).length && !wrong.length;
  if (!ok) bad++;
  console.log(`${ok ? 'ok   ' : 'FAIL '} xel_tattoos: a picture for each tattoo${wrong.length ? `, not in ${wrong.map(w => w[0])}` : ''}`);
}
// The same for xel_streetwear and the lines of the street people's clothes; `gaps` are places on the sheet.
{
  const folder = join(root, 'resources/xel_streetwear/pictures'), read = f => readFileSync(join(root, 'resources/xel_character', f), 'utf8').replaceAll('\r', '');
  const lines = {}, count = (sex, text) => { for (const m of text.matchAll(/^\t+(\w+) = \[\[\n([\s\S]*?)\]\]/gm)) if (m[1] !== 'donors') lines[`${sex}_${m[1]}`] ??= m[2].split('\n').filter(Boolean).length; };
  const gear = read('gear.luau').split(/^\tf = \{/m);
  gear.forEach((text, i) => count('mf'[i], text));
  for (const sex of 'mf') count(sex, read(`street_${sex}.luau`));
  const wrong = readdirSync(folder).filter(file => {
    const m = readFileSync(join(folder, file), 'utf8').match(/^Sheets\.(\w+) = \{ cols = 10, rows = (\d+), count = (\d+), (?:gaps = \{ ([\d, ]+) \}, )?picture = "([\w+/=]+)" \}/m);
    return !m || `${m[1]}.luau` !== file || Number(m[3]) !== lines[m[1]] || Number(m[2]) !== Math.ceil(m[3] / 10) || (m[4]?.split(', ') ?? []).some(g => Number(g) >= Number(m[3])) || Buffer.from(m[5], 'base64').toString('latin1', 4, 12) !== 'ftypavif';
  });
  if (wrong.length) bad++;
  console.log(`${wrong.length ? 'FAIL ' : 'ok   '} xel_streetwear: sheets as long as the lists of clothes${wrong.length ? `, not ${wrong}` : ''}`);
}
// What a resource sends players: 6 MiB at most, and the platform counts a picture as base64, a third more than
// its file. Over it the server doesn't start the resource.
for (const name of readdirSync(join(root, 'resources'))) {
  const folder = join(root, 'resources', name), manifest = join(folder, 'resource.toml');
  if (!existsSync(manifest)) continue;
  const text = readFileSync(manifest, 'utf8');
  const listed = [...text.matchAll(/^(?:client_scripts|ui_files|files|ui|models) = \[([^\]]*)\]/gm)].flatMap(m => m[1].match(/"[^"]+"/g) ?? []).map(f => f.slice(1, -1));
  const size = listed.reduce((sum, f) => sum + (/\.(luau|js|css|html|svg|json)$/.test(f) ? readFileSync(join(folder, f)).length : Math.ceil(readFileSync(join(folder, f)).length / 3) * 4) + f.length, 0);
  const ok = size < 6 * 1024 * 1024 - 100_000;
  if (!ok) bad++;
  if (!ok || listed.length > 20) console.log(`${ok ? 'ok   ' : 'FAIL '} size: ${name} sends ${(size / 1048576).toFixed(2)} MiB in ${listed.length} files`);
}
// Each sheet of pictures of the character screen, and where its wall is, is among the files players get.
{
  const folder = join(root, 'resources/xel_character'), sent = readFileSync(join(folder, 'resource.toml'), 'utf8');
  const lost = [...readFileSync(join(folder, 'sheets.luau'), 'utf8').matchAll(/(?:src|wall) = "([^"]+)"/g)].map(m => m[1]).filter(f => !sent.includes(`"ui/${f}"`) || !existsSync(join(folder, 'ui', f)));
  if (lost.length) bad++;
  console.log(lost.length ? `FAIL the character screen's pictures: not sent: ${lost.join(', ')}` : "ok   the character screen's pictures are all sent");
}
// Who tools/character-photos.mjs photographs: each choice once, in its order, made of what looks.luau has. The tool only runs
// on a PC with the game, so nobody would see here that a garment it dresses people in is gone.
{
  const tool = join(root, 'tools/character-photos'), people = readFileSync(join(tool, 'people.luau'), 'utf8'), looks = readFileSync(join(root, 'resources/xel_character/looks.luau'), 'utf8');
  const { VIEWS, SIZE, TILE, WINDOW, viewOf } = await import(pathToFileURL(join(tool, 'views.mjs'))), { cutClothes, tile } = await import(pathToFileURL(join(tool, 'cut.mjs')));
  const file = join(dir, 'people.luau'), wrong = [], last = {};
  writeFileSync(file, `${load('xel_character', ['config.luau', 'looks.luau', 'gear.luau', 'kit.luau', 'tattoos.luau', 'pieces.luau'])}\nExtra = {}\n${people}`);
  const r = spawnSync(luau, [file], { encoding: 'utf8', maxBuffer: 1 << 26 }), lines = r.status === 0 ? r.stdout.trim().split(/\r?\n/).map(l => l.split('\t')) : [];
  if (!lines.length) wrong.push(r.stderr || r.stdout);
  for (const [sex, part, n, , , view, , , , pieces] of lines) {
    const key = `${sex} ${part}`;
    if (+n !== (last[key] ?? 0) + 1) wrong.push(`${key} ${n} comes after ${last[key]}`);
    last[key] = +n;
    if (!VIEWS[view === '-' ? viewOf(sex, part) : view]?.[sex]) wrong.push(`${key} ${n} has no view`);
    if (pieces.split(' ').length < 12) wrong.push(`${key} ${n} is made of too little`);
  }
  for (const [hash] of people.matchAll(/\b[0-9a-f]{8}\b/g)) if (!looks.includes(hash)) wrong.push(`looks.luau has no ${hash}`);
  // Somebody made up, a red square, before the wall in a little more light than when it was empty.
  const empty = new Float32Array(SIZE * SIZE * 3), frame = new Float32Array(SIZE * SIZE * 3), inside = v => v >= 140 && v < 280;
  for (let i = 0; i < empty.length; i += 3) {
    empty.set([.36, .25, .8], i);
    frame.set(inside(i / 3 % SIZE) && inside(Math.floor(i / 3 / SIZE)) ? [.5, .1, .08] : [.4, .275, .88], i);
  }
  const t = tile(cutClothes(frame, empty), WINDOW), cover = (x, y) => t[(y * TILE.w + x) * 4 + 3], edge = x => (x - WINDOW.x) * TILE.w / WINDOW.w;
  if (cover(5, 5) !== 0 || cover(128, 150) !== 255 || cover(Math.round(edge(140)) - 4, 150) > 5 || cover(Math.round(edge(140)) + 4, 150) < 250) wrong.push('the wall is not where it should be on the tile');
  if (wrong.length) bad++;
  console.log(wrong.length ? `FAIL the pictures' people: ${wrong.slice(0, 5).join('; ')}` : `ok   the pictures' people: ${lines.length}, and somebody made up is cut out`);
}
// A script that uses XEL has the library loaded before it, on its side: without it the whole script stops at once.
{
  const without = [];
  for (const name of readdirSync(join(root, 'resources'))) {
    const toml = join(root, 'resources', name, 'resource.toml');
    if (name === 'xel_core' || !existsSync(toml)) continue; // the core has its own copy, in sdk/
    const list = key => [...(readFileSync(toml, 'utf8').match(new RegExp(`^${key}\\s*=\\s*\\[([^\\]]*)\\]`, 'm'))?.[1] ?? '').matchAll(/"([^"]+)"/g)].map(m => m[1]);
    for (const side of ['client_scripts', 'server_scripts']) {
      const files = [...list('shared_scripts'), ...list(side)], lib = files.indexOf('xel.luau');
      files.forEach((f, i) => {
        if (f === 'xel.luau' || !f.endsWith('.luau') || (lib >= 0 && lib < i)) return;
        if (/\bXEL[.:]/.test(readFileSync(join(root, 'resources', name, f), 'utf8').replace(/--.*/g, ''))) without.push(`${name}: ${f} (${side})`);
      });
    }
  }
  if (without.length) bad++;
  console.log(without.length ? `FAIL  XEL used without xel.luau: ${without.join(', ')}` : 'ok    every script that uses XEL loads xel.luau first');
}
// The platform has two kinds of resources, and most functions named LikeThis are only in the ones with an fxmanifest.lua. In ours they are nil:
// behind a check, what hangs on them never happens, and a stand-in that has them hides it. These are the ones ours have.
{
  const ours = new Set(['SetCursorLocation', 'IsNuiFocused', 'IsNuiReady', 'IsTitleOverlayOpen', 'RegisterNUICallback', 'SendNUIMessage', 'SetNuiFocus', 'SetNuiFocusKeepInput',
    'SetNuiPersistent', 'SetNuiRect', 'SetNuiVisible', 'SetStaminaDrainMultiplier', 'SixM']);
  const missing = [];
  for (const name of readdirSync(join(root, 'resources'))) {
    const folder = join(root, 'resources', name);
    if (!existsSync(join(folder, 'resource.toml')) || existsSync(join(folder, 'fxmanifest.lua'))) continue;
    const texts = readdirSync(folder, { recursive: true }).filter(f => f.endsWith('.luau')).map(f => [f,
      readFileSync(join(folder, f), 'utf8').replace(/--\[\[[^]*?\]\]|--.*/g, '').replace(/"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*'/g, '""')]);
    const all = texts.map(([, t]) => t).join('\n');
    for (const [f, t] of texts) for (const n of new Set([...t.matchAll(/(?<![.:\w])([A-Z][a-z]+[A-Z]\w*)(?=\s*[(,)])/g)].map(m => m[1])))
      if (!ours.has(n) && !new RegExp(`(?:local|function)\\s+(?:function\\s+)?${n}\\b|^\\s*${n}\\s*=`, 'm').test(all)) missing.push(`${name}/${f.replace(/\\/g, '/')}: ${n}`);
  }
  if (missing.length) bad++;
  console.log(missing.length ? `FAIL  functions our kind of resource doesn't have: ${missing.join(', ')}` : 'ok    no script counts on a function our kind of resource doesn\'t have');
}
// Every text the core's scripts name is in each language: one that isn't shows its key to players.
const scripts = folder => readdirSync(folder, { recursive: true }).filter(f => f.endsWith('.luau')).map(f => join(folder, f));
const locales = join(root, 'resources/xel_core/locales'), keys = {};
for (const f of readdirSync(locales)) keys[f.slice(0, -5)] = new Set([...readFileSync(join(locales, f), 'utf8').matchAll(/\["([a-z]+\.\w+)"\] = /g)].map(m => m[1]));
const families = new Set([...keys.en].map(k => k.split('.')[0]));
const missing = new Set();
for (const file of [...scripts(join(root, 'resources/xel_core/server')), ...scripts(join(root, 'resources/xel_core/client'))]) {
  // Where a text is looked up: L("..."), Core.tell(source, "...").
  const lines = readFileSync(file, 'utf8').split('\n').filter(l => /\bL\(|\btell\(/.test(l)).join('\n');
  for (const [, key] of lines.matchAll(/"([a-z]+\.\w+)"/g)) {
    // One that ends in _ is the start of several.
    if (!families.has(key.split('.')[0]) || key.endsWith('_')) continue;
    for (const lang in keys) if (!keys[lang].has(key)) missing.add(`${lang}: ${key}`);
  }
}
for (const key of keys.en) if (!keys.fr.has(key)) missing.add(`fr: ${key}`);
if (missing.size) bad++;
console.log(missing.size ? `FAIL  texts missing: ${[...missing].sort().join(', ')}` : `ok    texts: ${keys.en.size} in each language`);
rmSync(dir, { recursive: true, force: true });
process.exit(bad ? 1 : 0);
