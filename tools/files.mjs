// Two checks on the files XEL is shipped as.
//   - No file under resources/ is above 1,000,000 bytes. Some hosting panels refuse an upload above 1 MB, some of
//     them without a word: the file ends up missing or cut short on the server, and players get a broken page.
//   - resources/xel_core/files.luau, the size of every file of xel_core's page in this version, is up to date. The
//     page measures what reached a player's game against it, and the server's console names a file that came short.
//   node tools/files.mjs            writes resources/xel_core/files.luau
//   node tools/files.mjs --check    only says what is wrong (exit code 1); tools/check-docs.mjs runs it
import { readFileSync, readdirSync, statSync, writeFileSync, existsSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const LIMIT = 1_000_000;
const wrong = [];

const walk = dir => readdirSync(dir, { withFileTypes: true }).flatMap(e => {
  const path = join(dir, e.name);
  return e.isDirectory() ? walk(path) : [path];
});
for (const file of walk(join(root, 'resources'))) {
  const size = statSync(file).size;
  if (size > LIMIT) wrong.push(`${file.slice(root.length + 1).replaceAll('\\', '/')} is ${size} bytes, above ${LIMIT}: hosting panels that stop uploads at 1 MB would cut it`);
}

// The page's files, as resource.toml lists them. A text file is counted with its lines ending in LF, as
// .gitattributes has them: a copy with CRLF is only bigger, and only a smaller one is said to be cut short.
const core = join(root, 'resources/xel_core');
const manifest = readFileSync(join(core, 'resource.toml'), 'utf8');
const listed = manifest.match(/^files = \[([^\]]*)\]/m)[1].match(/"[^"]+"/g).map(f => f.slice(1, -1));
const TEXT = /\.(html|css|js|svg|txt|json)$/;
const size = f => {
  const bytes = readFileSync(join(core, f));
  return TEXT.test(f) ? bytes.toString('latin1').replaceAll('\r\n', '\n').length : bytes.length;
};
const text = `-- Made by tools/files.mjs from resource.toml: run it after a change to a file of ui/.
-- The files of the page and their sizes in this version of XEL, in bytes. The page measures
-- what reached a player's game against them (client/page.luau): one that came short, such
-- as one a hosting panel cut at 1 MB, is named in the server's console.
UiFiles = {
${listed.map(f => `\t["${f}"] = ${size(f)},`).join('\n')}
}
`;
const out = join(core, 'files.luau');
const old = !existsSync(out) || readFileSync(out, 'utf8').replaceAll('\r\n', '\n') !== text;
if (process.argv.includes('--check')) {
  if (old) wrong.push('resources/xel_core/files.luau is old. Run: node tools/files.mjs');
} else if (old) {
  writeFileSync(out, text);
  console.log('written: resources/xel_core/files.luau');
}
console.log(wrong.length ? wrong.join('\n') : `every file is under ${LIMIT} bytes; the page's ${listed.length} files are listed`);
process.exit(wrong.length ? 1 : 0);
