#!/usr/bin/env node

import { readFileSync } from 'node:fs';

export function releaseNotesFromChangelog(changelog, versionWithBuild) {
  const version = versionWithBuild.split('+')[0];
  const sections = changelog.split(/^## /m).slice(1);
  const section = sections.find(
    (entry) => entry.startsWith(`${version}\n`) || entry.startsWith(`${version} - `),
  );
  if (!section || !section.includes(`\`${versionWithBuild}\``)) {
    throw new Error(`CHANGELOG.md has no entry for ${versionWithBuild}`);
  }
  return `${section.slice(section.indexOf('\n') + 1).trim()}\n`;
}

if (process.argv[1] && import.meta.url === new URL(`file://${process.argv[1]}`).href) {
  const versionWithBuild = process.argv[2];
  if (!versionWithBuild) {
    console.error('Usage: release-notes-from-changelog.mjs <version+build>');
    process.exit(1);
  }
  try {
    process.stdout.write(
      releaseNotesFromChangelog(readFileSync('CHANGELOG.md', 'utf8'), versionWithBuild),
    );
  } catch (error) {
    console.error(error.message);
    process.exit(1);
  }
}
