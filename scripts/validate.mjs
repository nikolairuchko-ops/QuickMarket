import { readFileSync } from 'node:fs';
import { writeFileSync, unlinkSync } from 'node:fs';
import { spawnSync } from 'node:child_process';

const html = readFileSync(new URL('../index.html', import.meta.url), 'utf8');
const manifest = JSON.parse(readFileSync(new URL('../manifest.webmanifest', import.meta.url), 'utf8'));
const required = ['id="market"', 'id="catalog"', 'id="builder"', 'id="projects"', 'localStorage', 'serviceWorker.register'];
for (const token of required) {
  if (!html.includes(token)) throw new Error('index.html is missing required feature: ' + token);
}
if (manifest.start_url !== '/' || manifest.scope !== '/') throw new Error('PWA manifest must use root scope');
const scripts = [...html.matchAll(/<script(?:\\s[^>]*)?>([\\s\\S]*?)<\\/script>/gi)].map(match => match[1]).filter(Boolean);
if (!scripts.length) throw new Error('No inline application script found');
for (let i = 0; i < scripts.length; i++) {
  const temp = new URL('./.quickmarket-check-' + i + '.js', import.meta.url);
  writeFileSync(temp, scripts[i]);
  const result = spawnSync(process.execPath, ['--check', temp.pathname], { encoding: 'utf8' });
  unlinkSync(temp);
  if (result.status !== 0) throw new Error(result.stderr || 'JavaScript syntax check failed');
}
console.log('Quick Market static validation passed.');
