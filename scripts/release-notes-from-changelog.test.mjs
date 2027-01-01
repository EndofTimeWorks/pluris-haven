import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import test from 'node:test';

import { releaseNotesFromChangelog } from './release-notes-from-changelog.mjs';

const changelog = `# Changelog

## 0.3.1-alpha.3

\`0.3.1-alpha.3+3008\`

- Restore subsystem groups.

## 0.3.1-alpha.2 - 2026-10-16

\`0.3.1-alpha.2+3007\`

- Earlier change.
`;

test('uses the reviewed changelog entry for the release body', () => {
  assert.equal(
    releaseNotesFromChangelog(changelog, '0.3.1-alpha.3+3008'),
    '`0.3.1-alpha.3+3008`\n\n- Restore subsystem groups.\n',
  );
});

test('refuses a missing build even when the version heading exists', () => {
  assert.throws(() => releaseNotesFromChangelog(changelog, '0.3.1-alpha.3+3009'), /no entry/);
});

test('prints the reviewed entry when run directly', () => {
  const script = new URL('./release-notes-from-changelog.mjs', import.meta.url).pathname;
  const result = spawnSync(process.execPath, [script, '0.3.1-alpha.3+3008'], {
    encoding: 'utf8',
  });
  assert.equal(result.status, 0, result.stderr);
  assert.match(result.stdout, /0\.3\.1-alpha\.3\+3008/);
});

test('does not print release notes without a version', () => {
  const script = new URL('./release-notes-from-changelog.mjs', import.meta.url).pathname;
  const result = spawnSync(process.execPath, [script], { encoding: 'utf8' });
  assert.notEqual(result.status, 0);
  assert.equal(result.stdout, '');
});
