/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The sheets of xel_character: ten tiles in a row, and beside each a small picture of where the wall is.
import { spawnSync } from 'node:child_process';
import { existsSync, readFileSync, writeFileSync, rmSync } from 'node:fs';
import { join } from 'node:path';
import { TILE } from './views.mjs';

const ACROSS = 10, EMPTY = [96, 80, 120]; // a place without a picture
const run = (ffmpeg, args, input) => {
  const r = spawnSync(ffmpeg, ['-hide_banner', '-loglevel', 'error', '-y', ...args], { input, maxBuffer: 1 << 30 });
  if (r.status !== 0) throw new Error(`${ffmpeg}: ${r.stderr?.toString().trim() || r.error?.message}`);
  return r.stdout;
};
// An AVIF picture under the name .webp, as the other sheets: a WebP that looks the same is too big for a resource.
const avif = (ffmpeg, file, w, h, pixels, format, filter, quality, effort) => {
  const made = file + '.avif';
  run(ffmpeg, ['-f', 'rawvideo', '-pix_fmt', format, '-s', `${w}x${h}`, '-i', '-', '-vf', filter, '-c:v', 'libaom-av1', '-still-picture', '1', '-crf', String(quality), '-b:v', '0',
    '-cpu-used', String(effort), '-row-mt', '1', '-color_range', 'pc', '-colorspace', 'bt709', '-color_primaries', 'bt709', '-color_trc', 'iec61966-2-1', '-frames:v', '1', '-f', 'avif', made], pixels);
  writeFileSync(file, readFileSync(made));
  rmSync(made);
};
const open = (ffmpeg, file, format) => run(ffmpeg, ['-i', file, '-frames:v', '1', '-f', 'rawvideo', '-pix_fmt', format, '-']);

// The line of sheets.luau about a part, and what it says.
function line(text, sex, part) {
  const m = text.match(new RegExp(`^\\t\\t${part} = \\{ src = "sheets/${sex}_${part}\\.webp".*?\\},$`, 'm'));
  if (!m) throw new Error(`sheets.luau has no line for ${sex} ${part}`);
  const rows = m[0].match(/rows = (\d+)/), count = m[0].match(/count = (\d+)/);
  return { was: m[0], rows: +rows[1], count: count ? +count[1] : null, gaps: m[0].match(/, gaps = \{[^}]*\}/)?.[0] ?? '' };
}

// Every tile of a sheet, red, green and blue; null without a sheet.
export function tilesOf(ffmpeg, folder, sex, part) {
  const file = join(folder, 'ui/sheets', `${sex}_${part}.webp`);
  if (!existsSync(file)) return null;
  const { rows, count } = line(readFileSync(join(folder, 'sheets.luau'), 'utf8'), sex, part), all = open(ffmpeg, file, 'rgb24'), across = TILE.w * ACROSS * 3;
  if (all.length !== across * TILE.h * rows) return null; // of another size: made before this tool
  return Array.from({ length: count ?? rows * ACROSS }, (_, k) => {
    const t = Buffer.alloc(TILE.w * TILE.h * 3);
    for (let y = 0; y < TILE.h; y++) all.copy(t, y * TILE.w * 3, (Math.floor(k / ACROSS) * TILE.h + y) * across + k % ACROSS * TILE.w * 3, (Math.floor(k / ACROSS) * TILE.h + y) * across + (k % ACROSS + 1) * TILE.w * 3);
    return t;
  });
}

// Puts tiles ({ number: its file }) on their sheet. The others stay as they are on it.
export function putOn(ffmpeg, folder, sex, part, tiles, quality) {
  const list = join(folder, 'sheets.luau'), text = readFileSync(list, 'utf8'), { was, rows: had, count, gaps } = line(text, sex, part);
  const last = Math.max(...Object.keys(tiles)), sheet = join(folder, 'ui/sheets', `${sex}_${part}.webp`), walls = join(folder, 'ui/sheets/walls', `${sex}_${part}.webp`);
  for (let k = (count ?? had * ACROSS) + 1; k < last; k++) if (!tiles[k]) throw new Error(`${sex} ${part}: ${last} can't go on the sheet before ${k} has a picture`);
  const all = Object.keys(tiles).length >= Math.max(last, count ?? last), rows = Math.max(had, Math.ceil(last / ACROSS)), w = TILE.w * ACROSS, h = TILE.h * rows, hw = w / 2, hh = h / 2;
  const colour = Buffer.alloc(w * h * 3), wall = Buffer.alloc(hw * hh, 255);
  for (let i = 0; i < colour.length; i += 3) { colour[i] = EMPTY[0]; colour[i + 1] = EMPTY[1]; colour[i + 2] = EMPTY[2]; }
  if (!all) {
    const old = open(ffmpeg, sheet, 'rgb24'), oldWall = existsSync(walls) ? open(ffmpeg, walls, 'gray') : null;
    if (old.length !== w * TILE.h * had * 3 || !oldWall) throw new Error(`${sex} ${part}: the sheet there is has tiles of another size, or no wall: take the whole part`);
    old.copy(colour);
    oldWall.copy(wall);
  }
  for (const [n, file] of Object.entries(tiles)) {
    const t = readFileSync(file), left = (n - 1) % ACROSS * TILE.w, top = Math.floor((n - 1) / ACROSS) * TILE.h;
    for (let y = 0; y < TILE.h; y++) for (let x = 0; x < TILE.w; x++) t.copy(colour, ((top + y) * w + left + x) * 3, (y * TILE.w + x) * 4, (y * TILE.w + x) * 4 + 3);
    for (let y = 0; y < TILE.h / 2; y++) for (let x = 0; x < TILE.w / 2; x++) {
      const i = (y * 2 * TILE.w + x * 2) * 4 + 3, cover = (t[i] + t[i + 4] + t[i + TILE.w * 4] + t[i + TILE.w * 4 + 4]) / 4;
      wall[(top / 2 + y) * hw + left / 2 + x] = 255 - Math.max(0, Math.min(255, (cover - 20) * 255 / 212)); // a faint shadow is still wall
    }
  }
  avif(ffmpeg, sheet, w, h, colour, 'rgb24', 'scale=out_color_matrix=bt709:out_range=pc:flags=accurate_rnd+full_chroma_int,format=yuv420p', quality, 3);
  avif(ffmpeg, walls, hw, hh, wall, 'gray', 'setparams=colorspace=bt709:color_primaries=bt709:color_trc=iec61966-2-1:range=pc', 60, 4);
  const now = `\t\t${part} = { src = "sheets/${sex}_${part}.webp", wall = "sheets/walls/${sex}_${part}.webp", cols = ${ACROSS}, rows = ${rows}${count === null ? '' : `, count = ${Math.max(count, last)}`}${gaps} },`;
  if (now !== was) writeFileSync(list, text.replace(was, () => now));
  return { changed: now !== was, all };
}

// Tiles side by side in an ordinary picture, to look at them.
export function overview(ffmpeg, file, tiles) {
  const rows = Math.ceil(tiles.length / ACROSS), w = TILE.w * ACROSS, h = TILE.h * rows, all = Buffer.alloc(w * h * 3);
  tiles.forEach((f, k) => {
    const t = readFileSync(f);
    for (let y = 0; y < TILE.h; y++) for (let x = 0; x < TILE.w; x++) t.copy(all, ((Math.floor(k / ACROSS) * TILE.h + y) * w + k % ACROSS * TILE.w + x) * 3, (y * TILE.w + x) * 4, (y * TILE.w + x) * 4 + 3);
  });
  run(ffmpeg, ['-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', `${w}x${h}`, '-i', '-', '-vf', 'scale=iw*3/4:-1:flags=area', '-frames:v', '1', file], all);
}
