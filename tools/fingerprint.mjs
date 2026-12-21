/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// What tools/install.mjs and tools/releases.mjs compare files by.
import { createHash } from 'node:crypto';

// A text file is the same file with Windows or Unix line ends.
export const fingerprint = data => createHash('sha256').update(data.includes(0) ? data : data.toString('utf8').replace(/\r\n/g, '\n')).digest('hex');
// Enough to tell versions of one file apart, in a list of thousands.
export const short = hash => hash.slice(0, 16);
