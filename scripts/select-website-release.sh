#!/usr/bin/env bash
set -euo pipefail

: "${GITHUB_REPOSITORY:?GITHUB_REPOSITORY is required}"
: "${RUNNER_TEMP:?RUNNER_TEMP is required}"

release_tag="$(
  gh api --paginate "repos/${GITHUB_REPOSITORY}/releases?per_page=100" \
    --jq '.[] | select(.draft == false and .published_at != null) | select(.tag_name | test("^mobile-v[0-9]+\\.[0-9]+\\.[0-9]+(-[0-9A-Za-z.-]+)?\\+[1-9][0-9]*$")) | "\(.published_at)\t\(.tag_name)"' |
    sort -r | sed -n '1s/^[^[:space:]]*[[:space:]]//p'
)"
[[ -n "${release_tag}" ]] || { echo 'No published mobile release was found.' >&2; exit 1; }

git fetch --no-tags origin "refs/tags/${release_tag}:refs/tags/${release_tag}" >/dev/null
git cat-file -e "${release_tag}^{tag}"

trusted_manual_fingerprint='1B6BE8AB1CAD7BB96CCE5C6FD26A61973E7ACB14'
trusted_ci_signing_fingerprint='BF89ABFBD583200EB70E43FA46525A21A09A8888'
GNUPGHOME="$(mktemp -d "${RUNNER_TEMP}/website-tag-verification.XXXXXXXX")"
export GNUPGHOME
trap 'rm -rf -- "${GNUPGHOME}"' EXIT
gpg --batch --import .github/keys/pluris-haven-release-tag.asc >/dev/null 2>&1
gpg --batch --import .github/keys/pluris-haven-ci-release-tag.asc >/dev/null 2>&1
for fingerprint in "${trusted_manual_fingerprint}" "${trusted_ci_signing_fingerprint}"; do
  imported="$(gpg --batch --with-colons --fingerprint "${fingerprint}" | awk -F: '$1 == "fpr" {print $10; exit}')"
  [[ "${imported}" == "${fingerprint}" ]] || { echo 'Trusted release key fingerprint does not match.' >&2; exit 1; }
done
verification="$(git verify-tag --raw "${release_tag}" 2>&1 || true)"
grep -Eq "\[GNUPG:\] VALIDSIG (${trusted_manual_fingerprint}|${trusted_ci_signing_fingerprint})( |$)" <<<"${verification}" || {
  echo 'Published mobile release tag lacks a trusted signature.' >&2
  exit 1
}

release_commit="$(git rev-parse "${release_tag}^{commit}")"
git merge-base --is-ancestor "${release_commit}" HEAD || {
  echo 'Published mobile release tag is not contained in main.' >&2
  exit 1
}
printf '%s\n' "${release_tag}"
