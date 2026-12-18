const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(__dirname, '..');
const candidates = [
  path.join(root, 'node_modules', '@supabase', 'supabase-js', 'dist', 'umd', 'supabase.js'),
  path.join(root, 'node_modules', '@supabase', 'supabase-js', 'dist', 'umd', 'supabase.min.js')
];
const source = candidates.find(file => fs.existsSync(file));
if (!source) {
  throw new Error('Supabase UMD bundle was not found in the installed @supabase/supabase-js package.');
}
const publicDir = path.join(root, 'public');
fs.mkdirSync(publicDir, { recursive: true });
fs.copyFileSync(source, path.join(publicDir, 'supabase-client.js'));
console.log('Copied local Supabase browser bundle:', path.relative(root, source));
