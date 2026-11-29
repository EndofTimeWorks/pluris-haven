import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import test from 'node:test';

import {
  assertReleaseArtifacts,
  assertRequiredSecret,
  assertTestingTrack,
  tagDisposition,
  validateSecretKeyListing,
} from './official-release-policy.mjs';

const primary = '2C930C47DEED62EC7DAFDFE245FFF54B2D9F031C';
const signing = 'BF89ABFBD583200EB70E43FA46525A21A09A8888';
// Captured from GnuPG 2.4 --with-colons after importing an exported signing
// subkey without its primary secret-key material. The stub marker is field 15,
// not part of the record type.
const validListing = `sec:-:255:22:primary:::::::cSC:::#::ed25519:::0:
fpr:::::::::${primary}:
ssb:-:255:22:signing:::::::s::::::ed25519:::0:
fpr:::::::::${signing}:`;

const releaseWorkflows = [
  '../.github/workflows/create-official-mobile-tag.yml',
  '../.github/workflows/validate-release-marker.yml',
];

function workflowJob(source, name, nextName) {
  const start = source.indexOf(`\n  ${name}:`);
  assert.notEqual(start, -1, `Missing workflow job: ${name}`);
  const end =
    nextName === undefined ? source.length : source.indexOf(`\n  ${nextName}:`, start + 1);
  assert.notEqual(end, -1, `Missing workflow job after ${name}: ${nextName}`);
  return source.slice(start, end);
}

test('accepts only the unavailable expected primary and explicit signing subkey', () => {
  assert.doesNotThrow(() =>
    validateSecretKeyListing(validListing, {
      primaryFingerprint: primary,
      signingFingerprint: signing,
    }),
  );
});

test('rejects incorrect, usable, missing, and unexpected secret key material', () => {
  assert.throws(() =>
    validateSecretKeyListing(validListing, {
      primaryFingerprint: 'wrong',
      signingFingerprint: signing,
    }),
  );
  assert.throws(() =>
    validateSecretKeyListing(validListing, {
      primaryFingerprint: primary,
      signingFingerprint: 'wrong',
    }),
  );
  assert.throws(() =>
    validateSecretKeyListing(validListing.replace(':::#::', ':::::'), {
      primaryFingerprint: primary,
      signingFingerprint: signing,
    }),
  );
  assert.throws(() =>
    validateSecretKeyListing(
      `${validListing}\nssb:-:255:22:other:::::::s::::::ed25519:::0:\nfpr:::::::::OTHER:`,
      { primaryFingerprint: primary, signingFingerprint: signing },
    ),
  );
});

test('requires explicit secrets and safe tag retry behaviour', () => {
  assert.throws(() => assertRequiredSecret('', 'PLURIS_RELEASE_GPG_PRIVATE_KEY'));
  assert.equal(
    tagDisposition({ existingSha: '', expectedSha: 'sha', signerValid: false }),
    'create',
  );
  assert.equal(
    tagDisposition({ existingSha: 'sha', expectedSha: 'sha', signerValid: true }),
    'already-valid',
  );
  assert.throws(() =>
    tagDisposition({ existingSha: 'other', expectedSha: 'sha', signerValid: true }),
  );
  assert.throws(() =>
    tagDisposition({ existingSha: 'sha', expectedSha: 'sha', signerValid: false }),
  );
});

test('requires signed downloadable artefacts and a non-production Play track', () => {
  assert.doesNotThrow(() =>
    assertReleaseArtifacts(['apk', 'apk.asc', 'SHA256SUMS.txt', 'SHA256SUMS.txt.asc', 'BUILD.txt']),
  );
  assert.throws(() => assertReleaseArtifacts(['apk', 'SHA256SUMS.txt', 'BUILD.txt']));
  assert.doesNotThrow(() => assertTestingTrack('internal'));
  assert.doesNotThrow(() => assertTestingTrack('pre-alpha'));
  assert.throws(() => assertTestingTrack('production'));
});

test('release workflows decode changelogs before quiet matching', () => {
  for (const workflow of releaseWorkflows) {
    const source = readFileSync(new URL(workflow, import.meta.url), 'utf8');
    assert.doesNotMatch(source, /base64 --decode \| grep -Fq/);
    assert.doesNotMatch(source, /base64 --decode \| awk/);
    assert.match(source, /changelog="\$\(gh api[\s\S]*?base64 --decode\)"/);
    assert.match(source, /source_file="\$\(gh api[\s\S]*?base64 --decode\)"/);
    assert.match(source, /awk '\/\^version:\/ \{print \$2; exit\}' <<<"\$\{source_file\}"/);
    assert.match(source, /grep -Fq "\$\{source_version\}" <<<"\$\{changelog\}"/);
  }
});

test('mobile release publishes the reviewed changelog entry', () => {
  const workflow = readFileSync(
    new URL('../.github/workflows/mobile-release.yml', import.meta.url),
    'utf8',
  );
  assert.match(workflow, /node scripts\/release-notes-from-changelog\.mjs/);
  assert.doesNotMatch(workflow, /node scripts\/generate-release-notes\.mjs/);
});

test('mobile release waits for a tested Play APK before publication', () => {
  const workflow = readFileSync(
    new URL('../.github/workflows/mobile-release.yml', import.meta.url),
    'utf8',
  );
  const publish = workflowJob(workflow, 'publish', 'website');
  assert.match(publish, /if: github\.event_name == 'workflow_dispatch' && inputs\.publish_release/);
  assert.match(publish, /scripts\/verify-tested-play-apk\.sh "\$\{EXPECTED_SHA256\}" "\$\{apk\}"/);
  assert.ok(
    publish.indexOf('Require tested Play APK') < publish.indexOf('Create immutable GitHub Release'),
  );
  assert.match(workflow, /publish_release:[\s\S]*?default: false[\s\S]*?type: boolean/);
});

test('website workflows deploy the latest signed mobile release', () => {
  const workflow = readFileSync(
    new URL('../.github/workflows/deploy-website.yml', import.meta.url),
    'utf8',
  );
  assert.match(workflow, /github\.event_name == 'workflow_call'/);
  assert.match(workflow, /github\.event\.workflow_run\.event == 'push'/);
  assert.doesNotMatch(workflow, /github\.event_name == 'push'/);
  const deploy = readFileSync(new URL('./deploy-built-website.sh', import.meta.url), 'utf8');
  const release = readFileSync(
    new URL('../.github/workflows/mobile-release.yml', import.meta.url),
    'utf8',
  );
  const repair = readFileSync(
    new URL('../.github/workflows/update-website-release.yml', import.meta.url),
    'utf8',
  );

  assert.match(workflow, /scripts\/select-website-release\.sh/);
  assert.match(workflow, /scripts\/update-website-release\.sh/);
  assert.match(workflow, /scripts\/deploy-built-website\.sh/);
  assert.doesNotMatch(workflowJob(workflow, 'deploy'), /^    env:/m);
  for (const stepName of ['Install website dependencies', 'Validate website release build']) {
    const step = workflow.split(`      - name: ${stepName}\n`)[1].split('      - name: ')[0];
    assert.doesNotMatch(step, /secrets\./);
  }
  assert.match(
    workflow,
    /- name: Deploy validated website build over SSH\n        env:\n          DEPLOY_HOST: \$\{\{ secrets\.WEBSITE_DEPLOY_HOST \}\}/,
  );
  assert.match(workflow, /REQUESTED_TAG[\s\S]*?latest published signed mobile release/);
  assert.match(deploy, /git pull --ff-only origin main && test/);
  assert.match(deploy, /\$\{source_sha\}/);
  assert.match(deploy, /scripts\/activate-website-build\.sh/);
  for (const source of [release, repair]) {
    assert.match(source, /uses: \.\/\.github\/workflows\/deploy-website\.yml/);
    assert.match(source, /release_tag:/);
    assert.doesNotMatch(source, /gh pr create/);
  }
  assert.match(
    workflowJob(release, 'website'),
    /source_sha: \$\{\{ needs\.metadata\.outputs\.release_sha \}\}/,
  );
});

test('official tag workflow configures an annotated-tag identity', () => {
  const source = readFileSync(
    new URL('../.github/workflows/create-official-mobile-tag.yml', import.meta.url),
    'utf8',
  );
  assert.match(source, /git config user\.name 'Pluris Haven Release Bot'/);
  assert.match(source, /git config user\.email 'git-bot@endoftime\.works'/);
  assert.ok(source.indexOf('git config user.name') < source.indexOf('tag --sign'));
});

test('official tag signing job retains credentials for the tag push', () => {
  const source = readFileSync(
    new URL('../.github/workflows/create-official-mobile-tag.yml', import.meta.url),
    'utf8',
  );
  const signJob = source.slice(source.indexOf('\n  sign:'));
  assert.match(signJob, /persist-credentials: true/);
});

test('official tag creation explicitly dispatches the validated release workflow', () => {
  const tagWorkflow = readFileSync(
    new URL('../.github/workflows/create-official-mobile-tag.yml', import.meta.url),
    'utf8',
  );
  const dispatch = workflowJob(tagWorkflow, 'dispatch-release');
  assert.match(dispatch, /needs\.sign\.result == 'success'/);
  assert.match(dispatch, /actions: write/);
  assert.match(dispatch, /gh workflow run mobile-release\.yml/);
  assert.match(dispatch, /--ref main/);
  assert.match(dispatch, /--field release_tag="\$\{RELEASE_TAG\}"/);

  const release = readFileSync(
    new URL('../.github/workflows/mobile-release.yml', import.meta.url),
    'utf8',
  );
  assert.match(release, /workflow_dispatch:[\s\S]*?release_tag:[\s\S]*?required: true/);
  assert.match(release, /git checkout --detach "\$\{RELEASE_TAG\}"/);
  assert.match(release, /git merge-base --is-ancestor "\$\{release_commit\}" origin\/main/);
  assert.doesNotMatch(release, /release marker is no longer the current main tip/);
});

test('official release jobs build the validated tag and trust both public signing keys', () => {
  const release = readFileSync(
    new URL('../.github/workflows/mobile-release.yml', import.meta.url),
    'utf8',
  );
  for (const [job, nextJob] of [
    ['ios', 'android'],
    ['android', 'play-internal'],
    ['play-internal', 'publish'],
    ['publish', 'website'],
  ]) {
    assert.match(
      workflowJob(release, job, nextJob),
      /ref: \$\{\{ needs\.metadata\.outputs\.tag \}\}/,
    );
  }
  for (const workflow of [
    '../.github/workflows/mobile-release.yml',
    '../.github/workflows/publish-play-track.yml',
  ]) {
    const source = readFileSync(new URL(workflow, import.meta.url), 'utf8');
    assert.match(source, /pluris-haven-release-tag\.asc/);
    assert.match(source, /pluris-haven-ci-release-tag\.asc/);
    assert.match(source, /git verify-tag --raw/);
  }
  const selector = readFileSync(new URL('./select-website-release.sh', import.meta.url), 'utf8');
  assert.match(selector, /pluris-haven-release-tag\.asc/);
  assert.match(selector, /pluris-haven-ci-release-tag\.asc/);
  assert.match(selector, /git verify-tag --raw/);
});

test('credential-bearing mobile release jobs require the official environment', () => {
  const release = readFileSync(
    new URL('../.github/workflows/mobile-release.yml', import.meta.url),
    'utf8',
  );
  const android = workflowJob(release, 'android', 'play-internal');
  const playInternal = workflowJob(release, 'play-internal', 'publish');
  assert.match(android, /\n    environment: official-release\n/);
  assert.match(android, /secrets\.ANDROID_KEYSTORE_BASE64/);
  assert.match(playInternal, /\n    environment: official-release\n/);
  assert.match(playInternal, /secrets\.GOOGLE_PLAY_SERVICE_ACCOUNT_JSON/);
  assert.match(playInternal, /play-generated-apk\.mjs select[\s\S]*?PLAY_APP_SIGNING_CERT_SHA256/);
  assert.match(playInternal, /:download\?alt=media/);
  assert.match(playInternal, /tracks\/\$\{PLAY_TRACK\}/);
  assert.match(playInternal, /select\(\.status == "completed"\)/);
  assert.match(playInternal, /index\(\$version_code\) != null/);
  assert.match(playInternal, /already contains completed build/);
  assert.ok(
    playInternal.indexOf('already contains completed build') < playInternal.indexOf('/bundles'),
  );

  const repair = readFileSync(
    new URL('../.github/workflows/publish-play-track.yml', import.meta.url),
    'utf8',
  );
  const repairPublish = workflowJob(repair, 'publish');
  assert.match(repairPublish, /\n    environment: official-release\n/);
  assert.match(repairPublish, /secrets\.GOOGLE_PLAY_SERVICE_ACCOUNT_JSON/);
});

test('debug GitHub releases are restricted to the exact current main tip', () => {
  const source = readFileSync(
    new URL('../.github/workflows/publish-debug-prerelease.yml', import.meta.url),
    'utf8',
  );
  const signer = workflowJob(source, 'sign-main-android', 'publish');
  const publisher = workflowJob(source, 'publish');

  assert.match(signer, /github\.event\.workflow_run\.head_branch == 'main'/);
  assert.match(signer, /\n    environment: debug-prerelease\n/);
  assert.match(signer, /if \[\[ "\$\{HEAD_SHA\}" != "\$\{main_sha\}" \]\]/);
  assert.match(signer, /works\.endoftime\.plurishaven\.debug/);
  assert.match(signer, /secrets\.DEBUG_KEYSTORE_BASE64/);
  assert.match(signer, /PLURIS_DEBUG_SIGNING_CERT_SHA256/);
  assert.match(signer, /certificate SHA-256 digest/);
  assert.doesNotMatch(publisher, /secrets\.DEBUG_KEY/);
  assert.match(publisher, /github\.event\.workflow_run\.head_branch == 'main'/);
  assert.match(publisher, /needs\.sign-main-android\.result == 'success'/);
  assert.match(publisher, /stable main debug-prerelease certificate/);
  assert.doesNotMatch(publisher, /disposable branch debug certificate/);
  assert.doesNotMatch(publisher, /Download tested branch Android debug APK/);
});

test('same-repository pull requests do not duplicate resource-heavy CI', () => {
  const source = readFileSync(new URL('../.github/workflows/ci.yml', import.meta.url), 'utf8');
  const fullValidationCondition =
    /if: >-\n      github\.event_name != 'pull_request' \|\|\n      github\.event\.pull_request\.head\.repo\.full_name != github\.repository/;

  for (const [job, nextJob] of [
    ['mobile', 'ios'],
    ['ios', 'website'],
    ['website', 'server'],
    ['server', 'ci-gate'],
  ]) {
    assert.match(workflowJob(source, job, nextJob), fullValidationCondition);
  }

  const gate = workflowJob(source, 'ci-gate');
  assert.doesNotMatch(source, /github\/codeql-action\/(?:init|analyze)/);
  assert.match(gate, /always\(\) &&/);
  assert.match(gate, /github\.event\.pull_request\.head\.repo\.full_name != github\.repository/);
});

test('branch policy accepts semantic release branches only when well formed', () => {
  const script = new URL('./check-branch-name.sh', import.meta.url);
  const check = (branch) => spawnSync(script.pathname, [branch], { encoding: 'utf8' });

  assert.equal(check('release/0.3.1-alpha.1').status, 0);
  assert.equal(check('release/1.0.0').status, 0);
  assert.equal(check('release/0.3').status, 1);
  assert.equal(check('release/0.3.1-alpha..1').status, 1);
});
