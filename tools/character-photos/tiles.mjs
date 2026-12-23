/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Shots and tiles on the disk, and the way from one to the other. As a worker (tools/character-photos.mjs starts several)
// it makes the tiles it is told to.
import { readFileSync, writeFileSync } from 'node:fs';
import { parentPort, workerData } from 'node:worker_threads';
import { deflateSync, inflateSync } from 'node:zlib';
import { cutClothes, cutHair, tile } from './cut.mjs';
import { awake, best, face, middle } from './find.mjs';
import { HAIR, HEADS, SIZE, WINDOW } from './views.mjs';

// A shot: what was asked for, the studio with nobody in it a moment before, and a few frames of them. The light changes from
// one run to the next, so each has its own. In the file: the length of the first, as text, then all of it.
export function saveShot(file, about, frames) {
  const text = Buffer.from(JSON.stringify(about)), size = Buffer.alloc(4), light = new Float16Array(frames.length * SIZE * SIZE * 3);
  frames.forEach((f, i) => light.set(f, i * f.length));
  size.writeUInt32LE(text.length);
  writeFileSync(file, Buffer.concat([size, text, deflateSync(Buffer.from(light.buffer), { level: 1 })]));
}
export function loadShot(file) {
  const all = readFileSync(file), from = 4 + all.readUInt32LE(0), b = inflateSync(all.subarray(from)), light = new Float16Array(b.buffer, b.byteOffset, b.length / 2), n = SIZE * SIZE * 3, frames = [];
  for (let i = 0; i < light.length; i += n) frames.push(Float32Array.from(light.subarray(i, i + n)));
  const [empty, ...rest] = frames;
  return { ...JSON.parse(all.subarray(4, from)), empty, frames: rest };
}

// The empty studio as a zoomed shot would show it.
export function zoomed(empty, zoom) {
  if (!zoom) return empty;
  const out = new Float32Array(empty.length), to = v => Math.max(0, Math.min(SIZE - 1, Math.round(v)));
  for (let y = 0; y < SIZE; y++) for (let x = 0; x < SIZE; x++) {
    const i = (to(zoom.y + y * zoom.scale) * SIZE + to(zoom.x + x * zoom.scale)) * 3;
    out.set(empty.subarray(i, i + 3), (y * SIZE + x) * 3);
  }
  return out;
}

// `like`: what the faces of the hair sheet have in common (find.mjs), or null without a sheet.
export function makeTile(shot, { floor, like } = {}) {
  const { sex, part } = shot;
  if (part === 'hair') {
    const at = HAIR[sex], one = like ? best(shot.frames.map(frame => ({ frame, ...face(frame, sex, at, like) })), sex, at) : { frame: awake(shot.frames), ...at };
    return tile(cutHair(one.frame, sex), { ...at, x: Math.max(0, one.x), y: one.y });
  }
  const usual = ['shoes', 'socks', 'legs', 'dress', 'bag', 'belt'].includes(part) ? 'dark,blue' : 'lit';
  const eyes = HEADS.has(part) && part !== 'glasses';
  const cut = cutClothes(eyes ? awake(shot.frames) : shot.frames.at(-1), zoomed(shot.empty, shot.zoom), floor ?? shot.floor ?? usual), at = { ...WINDOW };
  if (!shot.zoom) {
    const x = middle(cut.a, HEADS.has(part) ? 230 : 390);
    if (x) at.x = Math.max(1, Math.min(SIZE - at.w - 1, Math.round(x - at.w / 2)));
  }
  return tile(cut, at);
}

if (parentPort && workerData?.tiles) {
  for (const { from, to } of workerData.tiles) {
    try {
      const shot = loadShot(from);
      writeFileSync(to, makeTile(shot, { floor: workerData.floor, like: workerData.like?.[shot.sex] }));
      parentPort.postMessage({ to });
    } catch (e) { parentPort.postMessage({ to, error: e.message }); }
  }
}
