#!/usr/bin/env bash
set -euo pipefail

for name in DEPLOY_HOST DEPLOY_USER DEPLOY_KEY DEPLOY_KNOWN_HOSTS DEPLOY_PATH RELEASE_TAG RUNNER_TEMP GITHUB_RUN_ID GITHUB_RUN_ATTEMPT; do
  [[ -n "${!name:-}" ]] || { echo "Missing required website deployment value: ${name}" >&2; exit 1; }
done
: "${DEPLOY_KEY:?DEPLOY_KEY is required}"
[[ "${RELEASE_TAG}" =~ ^mobile-v[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?\+[1-9][0-9]*$ ]] || {
  echo 'Invalid mobile release tag for website deployment.' >&2
  exit 1
}
[[ "${GITHUB_RUN_ID}" =~ ^[0-9]+$ && "${GITHUB_RUN_ATTEMPT}" =~ ^[0-9]+$ ]] || {
  echo 'Invalid GitHub run identifier for website deployment.' >&2
  exit 1
}
test -f website/build/index.html || { echo 'Validated website build is missing.' >&2; exit 1; }
source_sha="$(git rev-parse HEAD)"

deploy_key="${RUNNER_TEMP}/website-deploy-key"
known_hosts="${RUNNER_TEMP}/website-known-hosts"
printf '%s\n' "${DEPLOY_KEY}" > "${deploy_key}"
printf '%s\n' "${DEPLOY_KNOWN_HOSTS}" > "${known_hosts}"
chmod 600 "${deploy_key}"

printf -v deploy_path_quoted '%q' "${DEPLOY_PATH}"
remote_command="cd ${deploy_path_quoted} && git pull --ff-only origin main && test \"\$(git rev-parse HEAD)\" = \"${source_sha}\" && RELEASE_TAG=${RELEASE_TAG} DEPLOY_ID=${GITHUB_RUN_ID}-${GITHUB_RUN_ATTEMPT} scripts/activate-website-build.sh"
tar -C website/build -cf - . |
  ssh \
    -i "${deploy_key}" \
    -o BatchMode=yes \
    -o StrictHostKeyChecking=yes \
    -o UserKnownHostsFile="${known_hosts}" \
    "${DEPLOY_USER}@${DEPLOY_HOST}" \
    "${remote_command}"
