/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Writes tools/releases.json: what every file of XEL's resources was in each release, as short fingerprints. With it
// tools/install.mjs knows a file nobody changed from one the owner did, however the server was installed: by hand, from
// the pack, or with the installer.
//   node tools/releases.mjs     from the git tags v*; run it for each new version, before its own tag (docs/dev/release.md)
import { execFileSync } from 'node:child_process';
import { writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { fingerprint, short } from './fingerprint.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const git = (...args) => execFileSync('git', args, { cwd: root, maxBuffer: 1 << 28 });
const tags = git('tag', '--list', 'v*', '--sort=v:refname').toString().split('\n').filter(Boolean);
const files = {}, seen = new Map();
for (const tag of tags) {
  // mode, kind, id, path
  for (const line of git('ls-tree', '-r', '-z', tag, 'resources').toString().split('\0').filter(Boolean)) {
    const [info, path] = line.split('\t');
    const key = path.slice('resources/'.length), id = info.split(' ')[2];
    if (!key.startsWith('xel_')) continue;
    if (!seen.has(id)) seen.set(id, short(fingerprint(git('cat-file', 'blob', id))));
    const all = files[key] ??= [];
    if (!all.includes(seen.get(id))) all.push(seen.get(id));
  }
}
const sorted = Object.fromEntries(Object.keys(files).sort().map(k => [k, files[k].join(' ')]));
writeFileSync(join(root, 'tools/releases.json'), JSON.stringify({ versions: tags.map(t => t.slice(1)), files: sorted }, null, 0).replaceAll('","', '",\n"') + '\n');
console.log(`${tags.length} releases (${tags.join(', ')}), ${Object.keys(sorted).length} files`);
