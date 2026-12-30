/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The two ends of the game: the orders the test server gets, and the picture of the game's own window.
import { spawn, spawnSync } from 'node:child_process';
import { readFileSync, renameSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { SIZE } from './views.mjs';

export const sleep = ms => new Promise(done => setTimeout(done, ms));

export class Orders {
  constructor(folder) { this.folder = folder; this.id = Math.floor(Date.now() / 100) % 1e9; }
  answer() { try { return JSON.parse(readFileSync(join(this.folder, 'state.json'), 'utf8')); } catch { return null; } }
  // Gives an order and waits for what became of it: { state: 'ready' | 'finished' | 'failed' | 'nobody' | 'company' | 'left' | 'silent', note }.
  async give(order, wait = 30000) {
    const id = ++this.id, file = join(this.folder, 'orders.json');
    writeFileSync(file + '.new', JSON.stringify({ ...order, id }));
    // The server may be reading the last one at this moment.
    for (let tries = 0; ; tries++) try { renameSync(file + '.new', file); break; } catch (e) { if (tries > 20) throw e; await sleep(30); }
    for (const end = Date.now() + wait; Date.now() < end; await sleep(40)) {
      const a = this.answer();
      if (a?.id === id) return a;
    }
    return { id, state: 'silent' };
  }
}

// The middle of the game's window, many times a second, and of nothing else on the screen. It is taken in 16 bits a colour:
// linear light, 1 being an ordinary white, so what is brighter isn't lost.
export class Window {
  static async open(ffmpeg, game, keep = 24) {
    if (!/^[\w .-]+$/.test(game)) throw new Error('not the name of a program: ' + game);
    const source = `gfxcapture=window_exe='(?i)^${game.replaceAll('.', '\\.')}$':capture_cursor=0:output_fmt=16bit`;
    const look = spawnSync(ffmpeg, ['-hide_banner', '-f', 'lavfi', '-i', source, '-frames:v', '1', '-f', 'null', '-'], { encoding: 'utf8', timeout: 20000 });
    const size = look.stderr?.match(/Video: wrapped_avframe.*?, (\d+)x(\d+)/) ?? look.stderr?.match(/Video:.*?, (\d+)x(\d+)/);
    if (!size) throw new Error(`no picture of ${game}: is it running, and not minimised?\n${(look.stderr ?? String(look.error)).trim().split('\n').slice(-3).join('\n')}`);
    const w = new Window(), W = +size[1], H = +size[2];
    w.side = Math.floor(1664 * H / 2160 / 2) * 2;
    if (w.side > W) throw new Error(`the game's window is too narrow: ${W}x${H}`);
    const x = Math.floor((W - w.side) / 4) * 2, y = Math.floor(240 * H / 2160 / 2) * 2, bytes = w.side * w.side * 8;
    w.frames = [];
    const free = [];
    let buffer = Buffer.allocUnsafeSlow(bytes), have = 0, errors = '';
    w.program = spawn(ffmpeg, ['-hide_banner', '-loglevel', 'error', '-f', 'lavfi', '-i',
      `${source}:max_framerate=20:crop_left=${x}:crop_top=${y}:crop_right=${W - w.side - x}:crop_bottom=${H - w.side - y},hwdownload,format=rgbaf16le`,
      '-fps_mode', 'passthrough', '-c:v', 'rawvideo', '-f', 'rawvideo', '-'], { stdio: ['ignore', 'pipe', 'pipe'] });
    w.program.stderr.on('data', d => errors += d);
    w.program.on('exit', () => w.gone = true);
    w.program.stdout.on('data', data => {
      for (let i = 0; i < data.length;) {
        const n = Math.min(data.length - i, bytes - have);
        data.copy(buffer, have, i, i + n);
        have += n; i += n;
        if (have < bytes) continue;
        w.frames.push(buffer);
        while (w.frames.length > keep) free.push(w.frames.shift());
        buffer = free.pop() ?? Buffer.allocUnsafeSlow(bytes);
        have = 0;
      }
    });
    for (const end = Date.now() + 8000; !w.frames.length; await sleep(50)) if (w.gone || Date.now() > end) { w.close(); throw new Error('no picture of the game: ' + errors); }
    return w;
  }
  close() { this.program.kill(); }
  // A frame of ours from one of the window's. `zoom`: only the square of it from x, y on, each point `scale` of ours wide.
  frame(raw, zoom = { x: 0, y: 0, scale: 1 }) {
    const f = new Float16Array(raw.buffer, raw.byteOffset, raw.length / 2), out = new Float32Array(SIZE * SIZE * 3), k = this.side / SIZE, step = zoom.scale * k;
    // Which of the window's points each of ours covers, and how much of them.
    const cover = from => Array.from({ length: SIZE }, (_, i) => {
      const a = from * k + i * step, b = a + step, list = [];
      for (let p = Math.floor(a); p < b; p++) list.push([Math.max(0, Math.min(this.side - 1, p)), (Math.min(b, p + 1) - Math.max(a, p)) / step]);
      return list;
    });
    const xs = cover(zoom.x), ys = cover(zoom.y);
    for (let y = 0, o = 0; y < SIZE; y++) for (let x = 0; x < SIZE; x++, o += 3) for (const [v, part] of ys[y]) for (const [u, much] of xs[x]) {
      const i = (v * this.side + u) * 4, t = part * much;
      out[o] += f[i] * t; out[o + 1] += f[i + 1] * t; out[o + 2] += f[i + 2] * t;
    }
    return out;
  }
  get last() { return this.frames.at(-1); }
  // A few of the window's points, to see quickly how much two moments differ.
  glance(raw) {
    const f = new Float16Array(raw.buffer, raw.byteOffset, raw.length / 2), out = [], step = Math.floor(this.side / 64);
    for (let y = step; y < this.side; y += step) for (let x = step; x < this.side; x += step) out.push(Math.log(.05 + f[(y * this.side + x) * 4 + 1]));
    return out;
  }
}
