// The song drawn round the logo, as music channels do: a closed wave, the bass at the bottom and
// the same on both sides, in colours that run after one another, and a beat the logo moves to.
//   const waves = Waves(canvas, analyser, { colours, radius, reach, pulse, heard, beat }); waves.stop();
// `colours`: from the back to the front, then the disc's. `heard()`: whether the player hears the
// song; the wave lies down while they don't. `beat(scale)`: how big to draw the logo. `radius` of
// the circle and `reach` of the waves: parts of the canvas's width. `pulse`: how much it all beats.
window.Waves = (canvas, ears, { colours, radius: round, reach: far, pulse, heard, beat }) => {
  const SIDE = 64, LOW = 42, HIGH = 5600; // points on each side, and the sounds they show, in Hz
  const REACH = [1.5, 1.28, 1.1, 0.86], SPEED = [4.5, 7.5, 12, 26]; // of each colour: how far, how quick
  const ctx = canvas.getContext('2d'), sound = new Uint8Array(ears.frequencyBinCount);
  const now = new Float32Array(SIDE), peaks = new Float32Array(SIDE).fill(0.1), layers = REACH.map(() => new Float32Array(SIDE));
  const bin = ears.context.sampleRate / ears.fftSize;
  const at = i => LOW * Math.pow(HIGH / LOW, Math.pow(Math.max(0, i) / (SIDE - 1), 0.8)) / bin; // where a point is in `sound`: little room for the bass
  let kick = 0, last = performance.now(), frame = 0;

  // How loud each point is now, from 0 to 1: against its own loudest of late for the most part,
  // so that a quiet song and the weaker high sounds dance as well as the bass.
  function listen(dt) {
    ears.getByteFrequencyData(sound);
    let top = 0;
    for (let i = 0; i < SIDE; i++) {
      const from = at(i - 0.5), to = Math.max(at(i + 0.5), from + 1);
      let sum = 0, n = 0;
      for (let b = Math.floor(from); b < to; b++) { sum += sound[b]; n++; }
      now[i] = sum / n / 255;
      peaks[i] = Math.max(now[i], peaks[i] * Math.exp(-dt / 7), 0.1);
      top = Math.max(top, peaks[i]);
    }
    const on = heard();
    for (let i = 0; i < SIDE; i++) {
      const loud = on ? now[i] / (0.75 * peaks[i] + 0.25 * top) : 0;
      now[i] = Math.pow(Math.max(0, loud - 0.42) / 0.58, 1.7); // what is always there is no beat
    }
    for (let pass = 0; pass < 2; pass++) { // no needles
      let before = now[0];
      for (let i = 0; i < SIDE; i++) {
        const here = now[i];
        now[i] = (before + 2 * here + now[Math.min(i + 1, SIDE - 1)]) / 4;
        before = here;
      }
    }
    let bass = 0;
    for (let i = 0; i < 10; i++) bass += now[i] / 10;
    kick += (bass - kick) * (1 - Math.exp(-dt * (bass > kick ? 24 : 7)));
  }

  // One colour: round from the bottom, up the right side, down the left, through the middles.
  function wave(values, radius, reach) {
    const points = [];
    for (let k = 0; k < SIDE * 2 - 2; k++) {
      const i = k < SIDE ? k : 2 * SIDE - 2 - k, angle = Math.PI / 2 - Math.PI * k / (SIDE - 1);
      const r = radius + reach * values[i];
      points.push([Math.cos(angle) * r, Math.sin(angle) * r]);
    }
    const mid = (a, b) => [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2];
    ctx.beginPath();
    ctx.moveTo(...mid(points[points.length - 1], points[0]));
    points.forEach((p, k) => ctx.quadraticCurveTo(...p, ...mid(p, points[(k + 1) % points.length])));
    ctx.fill();
  }

  function draw(time) {
    frame = requestAnimationFrame(draw);
    if (time - last < 11) return; // a screen of 144 or 240 Hz: every second or third picture will do
    const dt = Math.min((time - last) / 1000, 0.1);
    last = time;
    listen(dt);
    const size = Math.round(canvas.clientWidth * devicePixelRatio);
    if (!size) return;
    if (canvas.width !== size) canvas.width = canvas.height = size;
    const scale = 1 + 0.06 * pulse * kick, radius = size * round * scale, reach = size * far;
    ctx.setTransform(1, 0, 0, 1, 0, 0);
    ctx.clearRect(0, 0, size, size);
    ctx.translate(size / 2, size / 2);
    layers.forEach((values, l) => {
      const step = 1 - Math.exp(-dt * SPEED[l]);
      for (let i = 0; i < SIDE; i++) values[i] += (now[i] - values[i]) * step;
      ctx.fillStyle = colours[l];
      wave(values, radius, reach * REACH[l]);
    });
    ctx.fillStyle = colours[4];
    ctx.beginPath();
    ctx.arc(0, 0, radius * 0.972, 0, Math.PI * 2);
    ctx.fill();
    beat(scale);
  }
  frame = requestAnimationFrame(draw);
  return { stop: () => cancelAnimationFrame(frame) };
};
