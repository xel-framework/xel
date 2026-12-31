/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
'use strict';
// Which of the eight places the mouse points at, by the way it goes, as with a stick that stays where it is pushed. The mouse pulls a
// point about, kept within REACH of the middle: what was done before is forgotten after that many pixels, so that the way
// the hand goes now is what counts. In small steps, or a fast mouse (few and long moves) would feel unlike a slow one.
const Aim = (() => {
  const REACH = 50; // pixels
  const STILL = 14; // nearer to the middle than that, it points nowhere: the place stays
  const STICK = 4; // degrees past the border before the place changes, so that it doesn't flicker there
  const STEP = 4;
  let x = 0;
  let y = 0;
  let sure = false; // it has pointed somewhere since the middle was set
  return {
    reset() { x = 0; y = 0; sure = false; },
    get sure() { return sure; },
    // How far the mouse went, and the place it points at until now. The place now: 0 is up, then clockwise.
    move(dx, dy, place) {
      const far = Math.hypot(dx, dy);
      const steps = Math.ceil(far / STEP);
      for (let i = 0; i < steps; i++) {
        x += dx / steps;
        y += dy / steps;
        const out = Math.hypot(x, y);
        if (out > REACH) { x *= REACH / out; y *= REACH / out; }
      }
      if (Math.hypot(x, y) < STILL) return place;
      const turn = (Math.atan2(x, -y) * 180) / Math.PI; // from the top
      const off = Math.abs(((((turn - place * 45 + 180) % 360) + 360) % 360) - 180);
      if (sure && off <= 22.5 + STICK) return place;
      sure = true;
      return (Math.round(turn / 45) + 8) % 8;
    },
  };
})();
