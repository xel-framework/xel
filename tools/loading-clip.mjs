/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Cuts a clip into parts for xel_loading, each a resource of its own: a resource sends players
// 6 MiB at most, so a clip of good quality doesn't fit in one. The parts are cut at keyframes,
// each as big as it may be, and play one after the other without a seam.
//
//   node tools/loading-clip.mjs <clip.webm> <the server's resources folder>
//
// The clip: a WebM, VP9, without sound, with a keyframe every two seconds or so (docs/addons/
// xel_loading.md says how to make it). FFPROBE and FFMPEG name the programs if they aren't on
// the path. Parts made before are replaced, and those no longer needed taken away.
import { cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { spawnSync } from 'node:child_process';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const template = join(root, 'resources', 'xel_loading', 'part');
const [clipArg, resourcesArg] = process.argv.slice(2);
if (!clipArg || !resourcesArg) {
  console.error('Use: node tools/loading-clip.mjs <clip.webm> <the server\'s resources folder>');
  process.exit(2);
}
const clip = resolve(clipArg), resources = resolve(resourcesArg);
if (!existsSync(clip)) throw new Error('no clip at ' + clip);
if (!existsSync(join(resources, 'xel_loading'))) throw new Error('no xel_loading in ' + resources + ': install XEL there first');

const NAME = 'xel_loading_clip_', MARK = "XEL loading screen's clip";
// A folder this tool made: only those are replaced or taken away.
const ours = dir => existsSync(join(dir, 'resource.toml')) && readFileSync(join(dir, 'resource.toml'), 'utf8').includes(MARK);
// What XEL's own test lets a resource send, as the platform counts it: text as it is, the rest as base64.
const LIMIT = 6 * 1024 * 1024 - 200_000;
const base64 = n => Math.ceil(n / 3) * 4;
const code = ['client.luau', 'ui/index.html'].reduce((n, f) => n + statSync(join(template, f)).size + f.length, 0) + 200;
const MOST = Math.floor((LIMIT - code - 'media/part.webm'.length) / 4) * 3 - 8192; // the clip's own header comes in each part

function run(program, args) {
  const r = spawnSync(program, args, { encoding: 'utf8', maxBuffer: 256 * 1024 * 1024 });
  if (r.error || r.status) throw new Error(`${program}: ${r.error?.message ?? r.stderr}`);
  return r.stdout;
}
const ffprobe = process.env.FFPROBE || 'ffprobe', ffmpeg = process.env.FFMPEG || 'ffmpeg';

// Keyframe to keyframe: where each stretch starts, and how big it is.
const probe = JSON.parse(run(ffprobe, ['-v', 'error', '-select_streams', 'v:0', '-show_entries', 'stream=codec_name:packet=pts_time,size,flags', '-of', 'json', clip]));
const codec = probe.streams?.[0]?.codec_name;
if (codec !== 'vp9' && codec !== 'vp8' && codec !== 'av1') console.warn(`The clip is ${codec}: pages play VP9 and VP8 for sure.`);
const stretches = [];
for (const p of probe.packets) {
  if (p.flags?.includes('K') || !stretches.length) stretches.push({ at: Number(p.pts_time), size: 0 });
  stretches[stretches.length - 1].size += Number(p.size);
}
// As few parts as may be, each as big as it may be.
const cuts = [];
let size = 0;
for (const [i, s] of stretches.entries()) {
  if (s.size > MOST) throw new Error(`From ${s.at}s to the next keyframe is ${s.size} bytes, more than a part holds (${MOST}): more keyframes (-g 60).`);
  if (size + s.size > MOST && i > 0) {
    cuts.push(s.at);
    size = 0;
  }
  size += s.size;
}
const count = cuts.length + 1;
for (let i = 1; i <= count; i++) {
  const dir = join(resources, NAME + i);
  if (existsSync(dir) && !ours(dir)) throw new Error(`${dir} wasn't made by this tool: move it or rename it first. Nothing was changed.`);
}

// Cut without changing a frame.
const temp = mkdtempSync(join(tmpdir(), 'xel-clip-'));
try {
  const args = ['-v', 'error', '-y', '-i', clip, '-map', '0:v:0', '-c', 'copy', '-f', 'segment', '-segment_format', 'webm', '-reset_timestamps', '1'];
  if (cuts.length) args.push('-segment_times', cuts.map(t => Math.max(0, t - 0.001).toFixed(3)).join(','));
  run(ffmpeg, [...args, join(temp, 'part%d.webm')]);
  const made = readdirSync(temp).filter(f => /^part\d+\.webm$/.test(f));
  if (made.length !== count) throw new Error(`${made.length} parts made instead of ${count}`);

  for (let i = 1; i <= count; i++) {
    const video = join(temp, `part${i - 1}.webm`), bytes = statSync(video).size;
    const sends = code + base64(bytes) + 'media/part.webm'.length;
    if (sends > LIMIT) throw new Error(`part ${i} would send ${sends} bytes, more than ${LIMIT}`);
    const dir = join(resources, NAME + i);
    rmSync(dir, { recursive: true, force: true });
    mkdirSync(join(dir, 'media'), { recursive: true });
    // First, so that a folder left half done is still known as this tool's.
    writeFileSync(join(dir, 'resource.toml'), [
      `description = "${MARK}, part ${i} of ${count}: made by tools/loading-clip.mjs"`,
      'version = "1"',
      'client_scripts = ["part.luau", "client.luau"]',
      'ui_page = "ui/index.html"',
      'files = ["ui/index.html", "media/part.webm"]',
      '',
    ].join('\n'));
    cpSync(join(template, 'client.luau'), join(dir, 'client.luau'));
    cpSync(join(template, 'ui'), join(dir, 'ui'), { recursive: true });
    cpSync(video, join(dir, 'media', 'part.webm'));
    writeFileSync(join(dir, 'part.luau'), `-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.\n-- Made by tools/loading-clip.mjs: which part of the clip this is.\nPART = ${i}\n`);
    console.log(`${NAME}${i}: ${(bytes / 1e6).toFixed(2)} MB of clip, sends ${(sends / 1048576).toFixed(2)} MiB`);
  }
} finally {
  rmSync(temp, { recursive: true, force: true });
}

// Parts of an earlier, longer clip: only folders this tool made.
for (const name of readdirSync(resources)) {
  const m = new RegExp(`^${NAME}(\\d+)$`).exec(name);
  if (m && Number(m[1]) > count && ours(join(resources, name))) {
    rmSync(join(resources, name), { recursive: true, force: true });
    console.log(`${name}: taken away`);
  }
}
console.log(`\n${count} parts. xel_loading plays them by itself. In the server's window: refresh, then`);
console.log('  ' + Array.from({ length: count }, (_, i) => `ensure ${NAME}${i + 1}`).join('\n  '));
