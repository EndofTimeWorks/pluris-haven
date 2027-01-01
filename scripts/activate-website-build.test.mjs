import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import {
  chmodSync,
  mkdirSync,
  mkdtempSync,
  readFileSync,
  readdirSync,
  rmSync,
  writeFileSync,
} from 'node:fs';
import { tmpdir } from 'node:os';
import { delimiter, join } from 'node:path';
import test from 'node:test';

const script = new URL('./activate-website-build.sh', import.meta.url).pathname;
const tag = 'mobile-v0.3.1-alpha.3+3008';

function runActivation({ health = '200', pageVersion = '0.3.1-alpha.3+3008' } = {}) {
  const root = mkdtempSync(join(tmpdir(), 'pluris-website-build-'));
  const website = join(root, 'website');
  const current = join(website, 'build');
  const payload = join(root, 'payload');
  const bin = join(root, 'bin');
  mkdirSync(join(current, 'download'), { recursive: true });
  mkdirSync(join(payload, 'download'), { recursive: true });
  mkdirSync(bin);
  writeFileSync(join(current, 'index.html'), 'previous release');
  writeFileSync(join(payload, 'index.html'), `new release ${pageVersion}`);
  writeFileSync(join(payload, 'download', 'index.html'), 'download page');
  const curl = join(bin, 'curl');
  writeFileSync(
    curl,
    health === '200' ? '#!/bin/sh\nprintf "site 0.3.1-alpha.3+3008"\n' : '#!/bin/sh\nexit 22\n',
  );
  chmodSync(curl, 0o755);

  const archive = spawnSync('tar', ['-C', payload, '-cf', '-', '.']);
  assert.equal(archive.status, 0, archive.stderr?.toString());
  const result = spawnSync('bash', [script], {
    encoding: 'utf8',
    input: archive.stdout,
    env: {
      ...process.env,
      WEBSITE_ROOT: website,
      WEBSITE_HEALTH_URL: 'http://localhost:8083/',
      RELEASE_TAG: tag,
      DEPLOY_ID: '123-1',
      PATH: `${bin}${delimiter}${process.env.PATH}`,
    },
  });
  return { root, website, current, result };
}

test('activates the checked build and retains the previous site', () => {
  const fixture = runActivation();
  try {
    assert.equal(fixture.result.status, 0, fixture.result.stderr);
    assert.match(readFileSync(join(fixture.current, 'index.html'), 'utf8'), /0.3.1-alpha.3/);
    assert.equal(
      readFileSync(join(fixture.website, '.build-previous-123-1', 'index.html'), 'utf8'),
      'previous release',
    );
  } finally {
    rmSync(fixture.root, { recursive: true, force: true });
  }
});

test('rejects a build for the wrong release without changing the site', () => {
  const fixture = runActivation({ pageVersion: '0.3.1-alpha.2+3007' });
  try {
    assert.equal(fixture.result.status, 1);
    assert.equal(readFileSync(join(fixture.current, 'index.html'), 'utf8'), 'previous release');
    assert.equal(
      readdirSync(fixture.website).some((entry) => entry.startsWith('.build-previous')),
      false,
    );
  } finally {
    rmSync(fixture.root, { recursive: true, force: true });
  }
});

test('restores the previous site when the live health check fails', () => {
  const fixture = runActivation({ health: '503' });
  try {
    assert.equal(fixture.result.status, 1);
    assert.equal(readFileSync(join(fixture.current, 'index.html'), 'utf8'), 'previous release');
    assert.match(fixture.result.stderr, /restored previous build/);
  } finally {
    rmSync(fixture.root, { recursive: true, force: true });
  }
});
