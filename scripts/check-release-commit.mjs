#!/usr/bin/env node

import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { parseReleaseMarker } from './release-marker.mjs';

export function checkReleaseCommit({ subject, pubspec, changelog }) {
  if (!subject.startsWith('release:')) return [];

  const version = parseReleaseMarker(subject);
  if (!version) return ['Release commits need an exact subject: release: <semantic-version>.'];

  const sourceVersion = /^version:\s*(\S+)\s*$/m.exec(pubspec)?.[1];
  if (
    !sourceVersion ||
    sourceVersion.split('+')[0] !== version ||
    !/\+[1-9][0-9]*$/.test(sourceVersion)
  ) {
    return [`Stage mobile/pubspec.yaml with version: ${version}+<build-number>.`];
  }

  const sections = changelog.split(/^## /m).slice(1);
  const section = sections.find((entry) => {
    const heading = entry.split('\n', 1)[0].trim();
    return heading === version || heading.startsWith(`${version} - `);
  });
  const sectionBody = section?.split('\n').slice(1).join('\n');
  if (!sectionBody?.includes(sourceVersion)) {
    return [`Stage a CHANGELOG.md section for ${version} that contains ${sourceVersion}.`];
  }
  return [];
}

if (process.argv[1] && import.meta.url === new URL(`file://${process.argv[1]}`).href) {
  const messageFile = process.argv[2];
  if (!messageFile) {
    console.error('Usage: check-release-commit.mjs <commit-message-file>');
    process.exit(2);
  }
  const subject = readFileSync(messageFile, 'utf8').split('\n', 1)[0];
  if (subject.startsWith('release:')) {
    try {
      const pubspec = execFileSync('git', ['show', ':mobile/pubspec.yaml'], { encoding: 'utf8' });
      const changelog = execFileSync('git', ['show', ':CHANGELOG.md'], { encoding: 'utf8' });
      const errors = checkReleaseCommit({ subject, pubspec, changelog });
      if (errors.length) {
        for (const error of errors) console.error(error);
        process.exitCode = 1;
      }
    } catch {
      console.error('Release check could not read staged mobile/pubspec.yaml and CHANGELOG.md.');
      process.exitCode = 1;
    }
  }
}
