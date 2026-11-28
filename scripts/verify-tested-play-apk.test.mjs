import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';

const script = new URL('./verify-tested-play-apk.sh', import.meta.url).pathname;

test('publishes only the Play APK whose SHA-256 was tested', () => {
  const directory = mkdtempSync(join(tmpdir(), 'pluris-play-apk-'));
  const apk = join(directory, 'tested.apk');
  try {
    writeFileSync(apk, 'synthetic Play APK');
    const digest = createHash('sha256').update('synthetic Play APK').digest('hex');
    const run = (expected, path = apk) => spawnSync(script, [expected, path], { encoding: 'utf8' });

    assert.equal(run(digest).status, 0);
    assert.equal(run(digest.toUpperCase()).status, 0);
    assert.match(run('').stderr, /requires the SHA-256/);
    assert.match(run('0'.repeat(64)).stderr, /differs from the tested APK/);
    assert.match(run(digest, join(directory, 'missing.apk')).stderr, /APK is missing/);
  } finally {
    rmSync(directory, { recursive: true, force: true });
  }
});
