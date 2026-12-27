#!/usr/bin/env bash
set -euo pipefail
git fetch --no-tags "$RUNNER_TEMP/candidate.bundle" HEAD
test "$(git rev-parse FETCH_HEAD)" = "$CANDIDATE"
test "$(git rev-parse "$CANDIDATE^1")" = "$GITHUB_SHA"
test "$(git rev-parse "$CANDIDATE^2")" = "$SOURCE_SHA"
test "$(git show "$CANDIDATE:VERSION")" = "$VERSION"
test "$(gh api repos/kakushindev/kyomei-core/releases/latest --jq .tag_name)" = "$UPSTREAM_TAG"
test "$(gh api "repos/$GITHUB_REPOSITORY/commits/main" --jq .sha)" = "$GITHUB_SHA"
git fetch --no-tags https://github.com/kakushindev/kyomei-core.git "refs/tags/$UPSTREAM_TAG"
test "$(git rev-parse 'FETCH_HEAD^{commit}')" = "$SOURCE_SHA"
tag="v$VERSION"
existing=$(git ls-remote origin "refs/tags/$tag")
test -z "$existing"
cd build/dist
image="Kyomei-$VERSION-macOS.dmg"
sed 's/^### Changes$/### 개선/' RELEASE_NOTES.md > notes.ko.md
gh release create "$tag" --repo "$GITHUB_REPOSITORY" --draft --target main \
  --title "Kyōmei $VERSION · 비공식 한국어 포크" --notes-file notes.ko.md \
  "$image" "$image.sha256" appcast.xml
for asset in "$image" "$image.sha256" appcast.xml; do
  gh release download "$tag" --repo "$GITHUB_REPOSITORY" --pattern "$asset" --output - | cmp - "$asset"
done
# The workflow token does not trigger the separate tag-push release workflow.
gh auth setup-git --hostname github.com
git push --atomic origin "$CANDIDATE:refs/heads/main" "$CANDIDATE:refs/tags/$tag"
gh release edit "$tag" --repo "$GITHUB_REPOSITORY" --draft=false --latest
