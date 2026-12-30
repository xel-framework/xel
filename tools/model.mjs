/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The number of an object of the game, from its name, as a map file takes it (docs/addons/xel_decor.md):
//   node tools/model.mjs prop_am_gazebo_01a prop_am_roadcone_01a
// It is the first half of MurmurHash3 (128 bits, x64) of the name in small letters. Any name gives a number, also one the
// game doesn't have: take names from a list of its objects, such as Kerosene's (github.com/ACDevkit/Kerosene).
import { pathToFileURL } from 'node:url';

const M = (1n << 64n) - 1n, C1 = 0x87c37b91114253d5n, C2 = 0x4cf5ad432745937fn;
const mul = (a, b) => (a * b) & M, add = (a, b) => (a + b) & M;
const turn = (x, by) => ((x << by) | (x >> (64n - by))) & M;
const mix = (k) => { k = mul(k ^ (k >> 33n), 0xff51afd7ed558ccdn); k = mul(k ^ (k >> 33n), 0xc4ceb9fe1a85ec53n); return k ^ (k >> 33n); };
const number = (bytes) => bytes.reduceRight((n, b) => (n << 8n) | BigInt(b), 0n); // the first byte is the smallest

export function model(name) {
  const bytes = [...Buffer.from(name.trim().toLowerCase())], whole = bytes.length - (bytes.length % 16);
  let a = 0n, b = 0n;
  const one = (k) => mul(turn(mul(k, C1), 31n), C2), two = (k) => mul(turn(mul(k, C2), 33n), C1);
  for (let i = 0; i < whole; i += 16) {
    a = add(mul(add(turn(a ^ one(number(bytes.slice(i, i + 8))), 27n), b), 5n), 0x52dce729n);
    b = add(mul(add(turn(b ^ two(number(bytes.slice(i + 8, i + 16))), 31n), a), 5n), 0x38495ab5n);
  }
  b ^= two(number(bytes.slice(whole + 8)));
  a ^= one(number(bytes.slice(whole, whole + 8)));
  a ^= BigInt(bytes.length); b ^= BigInt(bytes.length);
  a = add(a, b); b = add(b, a);
  return '0x' + add(mix(a), mix(b)).toString(16).padStart(16, '0');
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const names = process.argv.slice(2);
  if (!names.length) { console.error('node tools/model.mjs <name> [name ...]'); process.exit(2); }
  for (const name of names) console.log(`${model(name)}  ${name}`);
}
