#!/usr/bin/env bash
# Run only on a fresh checkout of the fork. Never run code from the merge here.
set -euo pipefail
upstream=kakushindev/kyomei-core
tag=$(gh api "repos/$upstream/releases/latest" --jq 'select(.draft == false and .prerelease == false) | .tag_name')
semver='(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)'
[[ "$tag" =~ ^v${semver}$ ]] || { echo "Invalid upstream release tag"; exit 1; }
git fetch --no-tags "https://github.com/$upstream.git" \
  "refs/tags/$tag:refs/upstream/release" refs/heads/main:refs/upstream/main
source_sha=$(git rev-parse 'refs/upstream/release^{commit}')
git merge-base --is-ancestor "$source_sha" refs/upstream/main
if git merge-base --is-ancestor "$source_sha" HEAD; then
  echo "Already integrated $upstream $tag ($source_sha)."
  exit 0
fi

base=$(git rev-parse HEAD)
current=$(cat VERSION)
version=${tag#v}
[[ "$current" =~ ^${semver}$ && "$(git show "$source_sha:VERSION")" == "$version" ]]
[[ "$(gh api "repos/$GITHUB_REPOSITORY/releases/latest" --jq .tag_name)" == "v$current" ]]
# A new upstream commit can share the fork's version. Keep Sparkle versions increasing.
if [[ "$(printf '%s\n' "$current" "$version" | sort -V | tail -1)" == "$current" ]]; then
  version="${current%.*}.$((${current##*.} + 1))"
fi
if git show-ref --verify --quiet "refs/tags/v$version"; then
  echo "Refusing to reuse v$version"; exit 1
fi

git config user.name 'github-actions[bot]'
git config user.email '41898282+github-actions[bot]@users.noreply.github.com'
if ! git merge --no-ff --no-commit "$source_sha"; then
  [[ "$(git diff --name-only --diff-filter=U)" == VERSION ]] || exit 1
fi
# Never accept changes to the fork's automation or build scripts unattended.
git diff --quiet "$base" -- .github scripts 'Package*.swift' .gitattributes .gitmodules || {
  echo "Review upstream build and workflow changes before merging."; exit 1
}
[[ -f VERSION && ! -L VERSION ]]
printf '%s\n' "$version" > VERSION
git add VERSION
git commit -m "동기화: 원본 $tag 반영 및 포크 $version 준비"
git bundle create "$RUNNER_TEMP/candidate.bundle" HEAD "^$base"
{
  echo "candidate=$(git rev-parse HEAD)"
  echo "source=$source_sha"
  echo "tag=$tag"
  echo "version=$version"
} >> "$GITHUB_OUTPUT"
