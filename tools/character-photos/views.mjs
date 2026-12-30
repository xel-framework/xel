/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Where the camera is for each part, and how what it sees becomes a tile.

// A frame: what the tools work on, SIZE points each way, from the middle of the game's window. Its middle 390 rows are
// what a view's `high` is about.
export const SIZE = 416, SEEN = 390;
export const TILE = { w: 256, h: 296 };

// high: metres of the person the picture is high. middle: its middle, from the middle of their body. far: how far away the
// camera is; above: how much higher it is than what it looks at; aside: how far beside them. turn: degrees they turn.
const both = (all, m, f) => ({ m: { far: 1.55, turn: 0, ...all, ...m }, f: { far: 1.55, turn: 0, ...all, ...f } });
const head = (high, m = .635, f = .515) => both({ high }, { middle: m, turn: 4 }, { middle: f, turn: 8 });
const body = both({ far: 5, turn: 4 }, { high: 1.18, middle: .21 }, { high: 1.12, middle: .12 });
const face = head(.38);
// A hand moves with every breath, so it is looked for in a wider picture. show: metres of it the tile is high;
// over: how far over the fingertips its middle is.
const hand = (show, over, all, m, f) => both({ far: 2, high: .44, show, over, ...all }, m, f);
const left = (show, over, m, f) => hand(show, over, { turn: -60 }, { middle: m, aside: -.11 }, { middle: f, aside: -.09 });
const right = (show, over, m, f) => hand(show, over, { turn: 60 }, { middle: m, aside: .11 }, { middle: f, aside: .09 });

export const VIEWS = {
  face, brows: face, beard: face, blush: face, lips: face, liner: face, shadow: face, glasses: face,
  hair: both({ above: .05, high: .5172 }, { middle: .715, turn: 8 }, { middle: .595, turn: 19 }),
  hat: head(.43, .634), mask: head(.43, .634), piercing: head(.35), neck: head(.5, .51, .445),
  top: body, jacket: body, vest: body,
  belt: both({ far: 4 }, { high: .84, middle: -.05, turn: 12 }, { high: .8, middle: -.07, turn: 12 }),
  badge: both({ far: 2, turn: -6 }, { high: .56, middle: .37 }, { high: .52, middle: .27 }),
  bag: both({ far: 5, turn: 160 }, { high: 1.18, middle: .21 }, { high: 1.12, middle: .12 }), // from behind
  dress: both({ far: 3.7, turn: 6 }, { high: 2.34, middle: -.253 }, { high: 2.18, middle: -.3 }),
  legs: both({ far: 3.4, turn: 10 }, { high: 1.46, middle: -.53 }, { high: 1.41, middle: -.55 }),
  shoes: both({ far: 2, above: .75 }, { high: .77, middle: -.91, turn: 10 }, { high: .66, middle: -.9, turn: 14 }),
  socks: both({ far: 2, above: .75 }, { high: .76, middle: -.86, turn: 10 }, { high: .7, middle: -.85, turn: 14 }),
  gloves: hand(.33, .125, {}, { high: .5, middle: -.19, aside: .265 }, { high: .48, middle: -.2, aside: .235 }),
  front: hand(.25, .155, {}, { middle: -.13, aside: .255 }, { middle: -.15, aside: .235 }), // a bracelet that only shows from there
  wristL: left(.26, .21, -.13, -.15), wristR: right(.26, .21, -.13, -.15),
  wristS: hand(.26, .21, { turn: 60 }, { middle: -.13, aside: .01 }, { middle: -.15, aside: -.01 }), // the inside of the left one
  ringL: left(.2, .07, -.17, -.19), ringR: right(.2, .07, -.17, -.19),
};
// The view of a part without one of its own: the hand most of its pieces are worn on.
const USUAL = { m: { watch: 'wristL', bracelet: 'wristR', ring: 'ringL' }, f: { watch: 'wristL', bracelet: 'wristR', ring: 'ringL', nails: 'ringL' } };
export const viewOf = (sex, part) => USUAL[sex][part] ?? part;

// What the camera has to do for a view. 1560 of 2160 lines of the window show `high`.
export function camera({ far, above = 0, aside = 0, high, middle }) {
  const away = Math.hypot(far, above);
  return { from: [aside, far, middle + above], to: [aside, 0, middle], fov: 2 * Math.atan(high * 2160 / 1560 / 2 / away) * 180 / Math.PI };
}

// The part of the frame a tile shows. A head is moved to the middle, or in hair to where the others have it.
export const WINDOW = { x: 24, y: 15, w: 336, h: 390 };
export const HAIR = { m: { x: 103, y: 80, w: 264, h: 306 }, f: { x: 88, y: 72, w: 281.6, h: 326.4 } };
export const HEADS = new Set(['hat', 'glasses', 'mask', 'neck', 'piercing', 'face', 'brows', 'beard', 'blush', 'lips', 'liner', 'shadow']);
