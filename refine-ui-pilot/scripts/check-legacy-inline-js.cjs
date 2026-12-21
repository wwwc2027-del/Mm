'use strict';
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const file = path.join(__dirname, '..', 'index.html');
const html = fs.readFileSync(file, 'utf8');
let checked = 0;
const scriptTag = /<script\\b([^>]*)>([\\s\\S]*?)<\\/script\\s*>/gi;
for (const match of html.matchAll(scriptTag)) {
  const attrs = match[1] || '';
  const source = match[2] || '';
  if (/\\bsrc\\s*=/.test(attrs) || !source.trim()) continue;
  if (/\\btype\\s*=\\s*["'](?:application\\/json|application\\/ld\\+json|importmap)["']/i.test(attrs)) continue;
  try {
    new vm.Script(source, { filename: 'index.html:inline-script-' + (++checked) });
  } catch (error) {
    console.error('Inline JavaScript syntax error in index.html:', error.message);
    process.exitCode = 1;
    break;
  }
}
if (process.exitCode) process.exit(process.exitCode);
if (!/\\b(?:const|let|var)\\s+GL_LISTS\\s*=/.test(html)) throw new Error('Required startup declaration GL_LISTS is missing.');
if (!/\\bfunction\\s+enterApp\\s*\\(/.test(html)) throw new Error('Required startup function enterApp is missing.');
console.log('Validated ' + checked + ' inline JavaScript blocks and required startup declarations.');
