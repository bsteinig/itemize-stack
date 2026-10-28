#!/usr/bin/env node
// Check and render release notes from itemize-web/src/content/release-notes.json,
// the single source for the in-app release notes and GitHub Release bodies.
// Dependency-free so CI can run it without installing packages. The web app's
// Zod schema (itemize-web/src/lib/release-notes.ts) is the full contract.
//
// Usage:
//   node scripts/release-notes.mjs check <version> [--after <previous-version>]
//   node scripts/release-notes.mjs title <version>
//   node scripts/release-notes.mjs render <version>
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const NOTES_PATH = join(
  dirname(fileURLToPath(import.meta.url)),
  '..',
  'itemize-web',
  'src',
  'content',
  'release-notes.json'
);
const IMAGE = 'ghcr.io/bsteinig/itemize-stack';
const SEMVER =
  /^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(?:-((?:0|[1-9]\d*|\d*[a-zA-Z-][0-9a-zA-Z-]*)(?:\.(?:0|[1-9]\d*|\d*[a-zA-Z-][0-9a-zA-Z-]*))*))?$/;
const SECTIONS = [
  ['new', 'New'],
  ['improved', 'Improved'],
  ['fixed', 'Fixed'],
  ['security', 'Security'],
];

function fail(message) {
  console.error(`release-notes: ${message}`);
  process.exit(1);
}

function splitVersion(version) {
  const [core, ...pre] = version.split('-');
  const prerelease = pre.join('-');
  return [core.split('.').map(Number), prerelease ? prerelease.split('.') : []];
}

// SemVer precedence; kept in step with compareVersions in itemize-web.
function compareVersions(a, b) {
  const [aCore, aPre] = splitVersion(a);
  const [bCore, bPre] = splitVersion(b);
  for (let i = 0; i < 3; i++) {
    if (aCore[i] !== bCore[i]) return aCore[i] - bCore[i];
  }
  if (!aPre.length || !bPre.length) return bPre.length - aPre.length;
  for (let i = 0; i < Math.min(aPre.length, bPre.length); i++) {
    const [x, y] = [aPre[i], bPre[i]];
    if (x === y) continue;
    const [xNum, yNum] = [/^\d+$/.test(x), /^\d+$/.test(y)];
    if (xNum && yNum) return Number(x) - Number(y);
    if (xNum !== yNum) return xNum ? -1 : 1;
    return x < y ? -1 : 1;
  }
  return aPre.length - bPre.length;
}

function isText(value) {
  return typeof value === 'string' && value.trim().length > 0;
}

function loadRelease(version) {
  if (!SEMVER.test(version ?? '')) {
    fail(`"${version}" is not a SemVer version (use 1.0.0-beta.1, without "v")`);
  }
  let notes;
  try {
    notes = JSON.parse(readFileSync(NOTES_PATH, 'utf8'));
  } catch (error) {
    fail(`cannot read ${NOTES_PATH}: ${error.message}`);
  }
  const releases = notes?.releases;
  if (!Array.isArray(releases) || releases.length === 0) {
    fail('release-notes.json has no releases');
  }
  const release = releases[0];
  if (release?.version !== version) {
    const found = releases.some((entry) => entry?.version === version);
    fail(
      found
        ? `${version} must be the first (newest) entry in release-notes.json`
        : `release-notes.json has no entry for ${version}; add one to itemize-web first`
    );
  }
  const problems = [];
  if (!/^\d{4}-\d{2}-\d{2}$/.test(release.date ?? '')) problems.push('date must be YYYY-MM-DD');
  if (!isText(release.title)) problems.push('title is required');
  if (!isText(release.summary)) problems.push('summary is required');
  const types = new Set(SECTIONS.map(([type]) => type));
  if (
    !Array.isArray(release.changes) ||
    release.changes.length === 0 ||
    !release.changes.every((change) => types.has(change?.type) && isText(change?.text))
  ) {
    problems.push(`changes must be non-empty, each with a type (${[...types].join(', ')}) and text`);
  }
  if (
    release.upgradeNotes !== undefined &&
    !(Array.isArray(release.upgradeNotes) && release.upgradeNotes.every(isText))
  ) {
    problems.push('upgradeNotes must be a list of text');
  }
  if (problems.length) fail(`entry for ${version}: ${problems.join('; ')}`);
  return release;
}

function render(release) {
  const lines = [release.summary.trim(), ''];
  for (const [type, heading] of SECTIONS) {
    const changes = release.changes.filter((change) => change.type === type);
    if (!changes.length) continue;
    lines.push(`### ${heading}`, '', ...changes.map((change) => `- ${change.text.trim()}`), '');
  }
  if (release.upgradeNotes?.length) {
    lines.push('### Upgrade notes', '', ...release.upgradeNotes.map((note) => `- ${note.trim()}`), '');
  }
  lines.push(
    '### Image',
    '',
    '```text',
    `${IMAGE}:${release.version}`,
    '```',
    '',
    'Back up the database and media together before upgrading. See docs/deployment.md.'
  );
  return `${lines.join('\n')}\n`;
}

const [command, version, ...rest] = process.argv.slice(2);
switch (command) {
  case 'check': {
    const release = loadRelease(version);
    const afterIndex = rest.indexOf('--after');
    const previous = afterIndex >= 0 ? rest[afterIndex + 1] : undefined;
    if (previous && compareVersions(version, previous) <= 0) {
      fail(`${version} must be newer than the latest release, ${previous}`);
    }
    console.log(`${release.version} (${release.date}): ${release.title}`);
    break;
  }
  case 'title': {
    const release = loadRelease(version);
    console.log(`Itemize ${release.version}: ${release.title.trim()}`);
    break;
  }
  case 'render':
    process.stdout.write(render(loadRelease(version)));
    break;
  default:
    fail('usage: release-notes.mjs <check|title|render> <version> [--after <previous>]');
}
