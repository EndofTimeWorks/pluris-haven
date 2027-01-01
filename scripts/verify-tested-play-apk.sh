#!/usr/bin/env bash
set -euo pipefail

expected_sha256="${1:-}"
apk="${2:-}"

if [[ ! "${expected_sha256}" =~ ^[0-9a-fA-F]{64}$ ]]; then
  echo 'Publishing requires the SHA-256 of the Play-generated APK tested on a device.' >&2
  exit 1
fi
if [[ ! -f "${apk}" ]]; then
  echo 'The Play-generated APK is missing.' >&2
  exit 1
fi

actual_sha256="$(sha256sum -- "${apk}" | cut -d' ' -f1)"
if [[ "${actual_sha256}" != "${expected_sha256,,}" ]]; then
  echo 'The Play-generated APK differs from the tested APK.' >&2
  exit 1
fi
