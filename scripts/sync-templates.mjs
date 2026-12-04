import { execFileSync } from 'node:child_process';
import { mkdtempSync, readdirSync, readFileSync, rmSync, statSync, writeFileSync, mkdirSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = dirname(fileURLToPath(import.meta.url));
const repoRoot = join(__dirname, '..');
const outFile = join(repoRoot, 'src', 'data', 'templates.json');

const repo = process.env.TEMPLATES_REPO || 'https://github.com/n-at-han-k/templates.git';
const branch = process.env.TEMPLATES_BRANCH || 'main';

const tmp = mkdtempSync(join(tmpdir(), 'templates-sync-'));

function run(cmd, args, opts = {}) {
  return execFileSync(cmd, args, { encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'], ...opts }).trim();
}

function extractDescription(flakeSource) {
  // Match: description = "..." (first occurrence)
  const m = flakeSource.match(/description\s*=\s*"([^"]*)"/);
  return m ? m[1] : '';
}

try {
  console.log(`Cloning ${repo} (${branch})...`);
  run('git', ['clone', '--depth', '1', '--branch', branch, repo, tmp]);

  const entries = readdirSync(tmp).sort();
  const templates = [];

  for (const name of entries) {
    if (name.startsWith('.')) continue;
    const full = join(tmp, name);
    let st;
    try { st = statSync(full); } catch { continue; }
    if (!st.isDirectory()) continue;

    const flakePath = join(full, 'flake.nix');
    let flakeSource;
    try { flakeSource = readFileSync(flakePath, 'utf8'); } catch { continue; }

    const flakeDescription = extractDescription(flakeSource);
    templates.push({
      name,
      description: flakeDescription || name,
      flakeDescription,
      template: `github:n-at-han-k/templates#${name}`,
      init: `nix flake init -t github:n-at-han-k/templates#${name}`,
      source: `https://github.com/n-at-han-k/templates/tree/${branch}/${name}`,
    });
  }

  mkdirSync(dirname(outFile), { recursive: true });
  writeFileSync(outFile, JSON.stringify(templates, null, 2) + '\n');
  console.log(`Wrote ${templates.length} templates to ${outFile}`);
  for (const t of templates) console.log(` - ${t.name}: ${t.description}`);
} finally {
  rmSync(tmp, { recursive: true, force: true });
}
