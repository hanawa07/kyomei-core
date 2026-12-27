#!/usr/bin/env bash
# Offline rehearsal with two repositories. Neither GitHub nor signing keys are used.
set -euo pipefail
scripts=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -r "$tmp"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_ALLOW_PROTOCOL=file
export GITHUB_REPOSITORY=example/fork RUNNER_TEMP="$tmp" GITHUB_OUTPUT="$tmp/output"
cd "$tmp"
git init -q -b main upstream
cd upstream
git config user.name test
git config user.email test@example.com
echo 1.1.0 > VERSION
git add VERSION
git commit -qm base
git tag v1.0.0
git clone -q --bare . ../fork
cd ..
git clone -q fork prepare
git clone -q fork publish
export GITHUB_SHA="$(git -C prepare rev-parse HEAD)"
for dir in prepare publish; do
  git -C "$dir" config "url.file://$tmp/upstream.insteadOf" https://github.com/kakushindev/kyomei-core.git
done
cat > gh <<'STUB'
#!/usr/bin/env bash
set -eu
case "$1 $2" in
  'api repos/kakushindev/kyomei-core/releases/latest') echo "$UPSTREAM_TAG" ;;
  'api repos/example/fork/releases/latest') echo v1.1.0 ;;
  'api repos/example/fork/commits/main') echo "$GITHUB_SHA" ;;
  'release create') cp *.dmg *.sha256 appcast.xml "$RUNNER_TEMP/" ;;
  'release download') cat "$RUNNER_TEMP/$7" ;;
  'auth setup-git') exit 0 ;;
  'release edit') touch "$RUNNER_TEMP/published" ;;
  *) exit 1 ;;
esac
STUB
chmod +x gh
export PATH="$tmp:$PATH" UPSTREAM_TAG=v1.0.0
cd prepare
"$scripts/prepare-sync.sh"
test ! -e "$GITHUB_OUTPUT"
git -C ../upstream commit -qm fix --allow-empty
git -C ../upstream tag v1.1.0
export UPSTREAM_TAG=v1.1.0
"$scripts/prepare-sync.sh"
grep -qx 'version=1.1.1' "$GITHUB_OUTPUT"

cd ../upstream
echo 1.2.0 > VERSION
git commit -qam feature
git tag -a v1.2.0 -m release
export UPSTREAM_TAG=v1.2.0
git clone -q ../fork ../next
cd ../next
git config "url.file://$tmp/upstream.insteadOf" https://github.com/kakushindev/kyomei-core.git
export GITHUB_OUTPUT="$tmp/next-output"
"$scripts/prepare-sync.sh"
grep -qx 'version=1.2.0' "$GITHUB_OUTPUT"
export VERSION=1.2.0 CANDIDATE="$(git rev-parse HEAD)" SOURCE_SHA="$(git rev-parse HEAD^2)"
cd ../publish
mkdir -p build/dist
echo '### Changes' > build/dist/RELEASE_NOTES.md
touch build/dist/Kyomei-1.2.0-macOS.dmg{,.sha256} build/dist/appcast.xml
"$scripts/publish-sync.sh"
test -e "$tmp/published"
test "$(git -C ../fork rev-parse main)" = "$CANDIDATE"
test "$(git -C ../fork rev-parse v1.2.0)" = "$CANDIDATE"
cd ../upstream
mkdir scripts
echo 'changed' > scripts/build-app.sh
echo 1.3.0 > VERSION
git add .
git commit -qm 'build change'
git tag v1.3.0
cd ../publish
export UPSTREAM_TAG=v1.3.0 GITHUB_OUTPUT="$tmp/blocked-output"
if "$scripts/prepare-sync.sh"; then exit 1; fi
test ! -e "$GITHUB_OUTPUT"
echo 'Sync rehearsal passed.'
