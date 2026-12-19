// The client scripts of the core and of the chat, run by the plain Luau program with a stand-in for the
// game: what they show, send and survive. `LUAU=path/to/luau node tests/client.test.mjs`
import { readFileSync, writeFileSync, mkdtempSync, rmSync, readdirSync, existsSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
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
  ['', 'client_cases.luau', 'xel_core'], ['NO_PAGE = true', 'client_text_cases.luau', 'xel_core'],
  ['', 'chat_cases.luau', 'xel_chat'], ['', 'character_cases.luau', 'xel_character', ['looks.luau', 'sheets.luau', 'pieces.luau']],
  ['', 'loading_cases.luau', 'xel_loading', undefined, 'Config.show, Config.video, Config.music, Config.loadingLine = "both", "", "", nil if NOTHING then Config.logo = "" elseif not DEFAULT then Config.video, Config.music = "media/clip.webm", "media/song.ogg" end if SHOW then Config.show, Config.waves = SHOW, false end for k, v in LOOK or {} do Config[k] = v end'],
  ['PART = 2', 'part_cases.luau', 'xel_loading', ['part/client.luau']],
  ['', 'screen_cases.luau', 'xel_core', undefined, '', example],
]) {
  const file = join(dir, cases);
  writeFileSync(file, [head, readFileSync(join(root, 'tests/client_host.luau'), 'utf8'), `resource = ${JSON.stringify(resource)}`, 'function LOAD()', load(resource, only, settings), 'end', extra, readFileSync(join(root, 'tests', cases), 'utf8')].join('\n'));
  const r = spawnSync(luau, [file], { encoding: 'utf8' });
  process.stdout.write(r.stdout);
  process.stderr.write(r.stderr);
  if (r.status || !/ 0 failed/.test(r.stdout)) bad++;
}
// What a resource sends players: 6 MiB at most, and the platform counts a picture as base64, a third more than
// its file. Over it the server doesn't start the resource.
for (const name of readdirSync(join(root, 'resources'))) {
  const folder = join(root, 'resources', name), manifest = join(folder, 'resource.toml');
  if (!existsSync(manifest)) continue;
  const text = readFileSync(manifest, 'utf8');
  const listed = [...text.matchAll(/^(?:client_scripts|ui_files|files|ui) = \[([^\]]*)\]/gm)].flatMap(m => m[1].match(/"[^"]+"/g) ?? []).map(f => f.slice(1, -1));
  const size = listed.reduce((sum, f) => sum + (/\.(luau|js|css|html|svg|json)$/.test(f) ? readFileSync(join(folder, f)).length : Math.ceil(readFileSync(join(folder, f)).length / 3) * 4) + f.length, 0);
  const ok = size < 6 * 1024 * 1024 - 200_000;
  if (!ok) bad++;
  if (!ok || listed.length > 20) console.log(`${ok ? 'ok   ' : 'FAIL '} size: ${name} sends ${(size / 1048576).toFixed(2)} MiB in ${listed.length} files`);
}
rmSync(dir, { recursive: true, force: true });
process.exit(bad ? 1 : 0);
