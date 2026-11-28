#!/usr/bin/env bash
set -euo pipefail

: "${RELEASE_TAG:?RELEASE_TAG is required}"
: "${DEPLOY_ID:?DEPLOY_ID is required}"
[[ "${RELEASE_TAG}" =~ ^mobile-v[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?\+[1-9][0-9]*$ ]] || exit 1
[[ "${DEPLOY_ID}" =~ ^[0-9]+-[0-9]+$ ]] || exit 1

site_root="${WEBSITE_ROOT:-website}"
build="${site_root}/build"
previous="${site_root}/.build-previous-${DEPLOY_ID}"
failed="${site_root}/.build-failed-${DEPLOY_ID}"
test -d "${build}" || { echo 'Current website build is missing; refusing release update.' >&2; exit 1; }
test ! -e "${previous}" && test ! -e "${failed}" || {
  echo 'A website build with this deployment ID already exists.' >&2
  exit 1
}

next="$(mktemp -d "${site_root}/.build-next.XXXXXXXX")"
trap 'if [[ -d "${next}" ]]; then rm -rf -- "${next}"; fi' EXIT
tar --no-same-owner --no-same-permissions -xf - -C "${next}"
test -f "${next}/index.html" && test -f "${next}/download/index.html" || {
  echo 'Website build is missing required pages.' >&2
  exit 1
}
grep -Fq "${RELEASE_TAG#mobile-v}" "${next}/index.html" || {
  echo 'Website build does not contain the expected release version.' >&2
  exit 1
}

mv -- "${build}" "${previous}"
if ! mv -- "${next}" "${build}"; then
  mv -- "${previous}" "${build}"
  exit 1
fi

version="${RELEASE_TAG#mobile-v}"
response="$(curl -fsS --compressed -H 'Cache-Control: no-cache' "${WEBSITE_HEALTH_URL:-http://localhost:8083/}?release=${version}")" || response=''
if [[ "${response}" != *"${version}"* ]]; then
  mv -- "${build}" "${failed}"
  mv -- "${previous}" "${build}"
  echo 'Website did not serve the expected release; restored previous build.' >&2
  exit 1
fi
echo "Website release ${RELEASE_TAG} deployed and served."
