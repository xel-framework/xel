/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The game behind frosted glass, under our HUD: blurred by itself, or drawn here from the photos client/glass.luau sends.
'use strict';

(() => {
  const { h, disc } = UI;
  const bars = {};
  const theirs = h('div', { id: 'theirs', 'aria-hidden': 'true' }, Object.entries({ health: 'heart', stamina: 'bolt' }).map(([key, picture]) => {
    bars[key] = h('i');
    return h('div', { class: 'need', 'data-need': key }, disc(picture, 24), h('span', { class: 'gauge-bar' }, bars[key]), h('i'));
  }));
  // The game behind, as its own weapon wheel leaves it: blurred, two thirds as bright, red a little to the right and the rest
  // to the left. The figures were measured on it, for a window 1920 wide; the photo is 320.
  const glass = document.getElementById('glass');
  const pane = glass.getContext('2d', { alpha: false });
  const layer = document.createElement('canvas');
  const ink = layer.getContext('2d');
  const LIGHT = { '#f00': 0.67, '#0f0': -1.33, '#00f': -1.33 };
  let coming = 0;
  let parts = '';
  let frosted = false;
  async function frost(png) {
    const mine = ++coming;
    const img = new Image();
    img.src = `data:image/png;base64,${png}`;
    try { await img.decode(); } catch { return; }
    if (!frosted || mine !== coming) return;
    const [w, h] = [img.width, img.height];
    if (glass.width !== w || glass.height !== h) for (const c of [glass, layer]) Object.assign(c, { width: w, height: h });
    pane.globalCompositeOperation = 'source-over';
    pane.fillStyle = '#000';
    pane.fillRect(0, 0, w, h);
    pane.globalCompositeOperation = 'lighter';
    for (const [colour, dx] of Object.entries(LIGHT)) {
      ink.globalCompositeOperation = 'source-over';
      ink.filter = `blur(${(14 * w) / 1920}px)`;
      ink.drawImage(img, -4, -4, w + 8, h + 8); // a little larger than the frame: the blur would darken its edges
      ink.filter = 'none';
      ink.globalCompositeOperation = 'multiply';
      ink.fillStyle = colour;
      ink.fillRect(0, 0, w, h);
      pane.globalAlpha = 0.67;
      pane.drawImage(layer, -2 + dx * (w / 320), -1, w + 4, h + 2); // a little larger: no edge without one of the three
    }
    pane.globalAlpha = 1;
    document.body.classList.add('glass');
  }
  UI.handlers.glass = (message) => {
    if (typeof message.photo === 'string') {
      parts = message.first ? message.photo : parts + message.photo;
      if (message.last && frosted) frost(parts);
    } else {
      const own = message.on === true && message.own === true; // the game blurs itself: nothing to draw
      frosted = message.on === true && !own;
      document.body.classList.toggle('blurred', own);
      if (theirs.parentNode !== document.getElementById('hud')) document.getElementById('hud').append(theirs);
      for (const [key, fill] of Object.entries(bars)) {
        // Their own bar of health, if they chose one, is up already.
        fill.parentNode.parentNode.hidden = typeof message[key] !== 'number' || (key === 'health' && UI.custom?.status?.health === true);
        fill.style.width = `${(message[key] ?? 0) * 100}%`;
      }
      if (!frosted) document.body.classList.remove('glass');
    }
  };
})();
