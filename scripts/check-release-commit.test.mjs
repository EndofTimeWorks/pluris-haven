import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import test from 'node:test';

import { checkReleaseCommit } from './check-release-commit.mjs';

const valid = {
  subject: 'release: 0.3.1-alpha.3',
  pubspec: 'name: pluris_haven\nversion: 0.3.1-alpha.3+3008\n',
  changelog:
    '# Changelog\n\n## 0.3.1-alpha.3 - 2026-11-21\n\nChanges in `0.3.1-alpha.3+3008`.\n\n## 0.3.1-alpha.2 - 2026-10-16\n',
};

test('accepts a matching staged release version and changelog section', () => {
  assert.deepEqual(checkReleaseCommit(valid), []);
  assert.deepEqual(
    checkReleaseCommit({
      ...valid,
      changelog: '# Changelog\n\n## 0.3.1-alpha.3\n\nBuild `0.3.1-alpha.3+3008`.\n',
    }),
    [],
  );
});

test('ignores ordinary commits', () => {
  assert.deepEqual(checkReleaseCommit({ ...valid, subject: 'fix: protect archive restore' }), []);
});

test('rejects malformed release markers and mismatched staged versions', () => {
  assert.equal(checkReleaseCommit({ ...valid, subject: 'release: banana' }).length, 1);
  assert.equal(
    checkReleaseCommit({ ...valid, pubspec: 'version: 0.3.1-alpha.2+3007\n' }).length,
    1,
  );
  assert.equal(checkReleaseCommit({ ...valid, pubspec: 'version: 0.3.1-alpha.3\n' }).length, 1);
});

test('requires the full build version in the matching changelog section', () => {
  assert.equal(
    checkReleaseCommit({
      ...valid,
      changelog: '# Changelog\n\n## 0.3.1-alpha.2 - old\n\n0.3.1-alpha.3+3008\n',
    }).length,
    1,
  );
  assert.equal(
    checkReleaseCommit({
      ...valid,
      changelog:
        '# Changelog\n\n## 0.3.1-alpha.3 - new\n\nNo build number.\n\n## 0.3.1-alpha.2 - old\n\n0.3.1-alpha.3+3008\n',
    }).length,
    1,
  );
});

test('reads the commit message from stdin', () => {
  const script = new URL('./check-release-commit.mjs', import.meta.url).pathname;
  const run = (subject) =>
    spawnSync(process.execPath, [script], { input: `${subject}\n`, encoding: 'utf8' });

  assert.equal(run('fix: keep local data').status, 0);
  assert.equal(run('release: banana').status, 1);
});
