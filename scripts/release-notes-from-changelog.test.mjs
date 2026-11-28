import assert from 'node:assert/strict';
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
