#!/usr/bin/env bash
set -euo pipefail
image="Kyomei-$VERSION-macOS.dmg"
(cd build/dist && shasum -a 256 "$image" > "$image.sha256")
hdiutil verify "build/dist/$image"
mnt=$(mktemp -d)
hdiutil attach "build/dist/$image" -readonly -nobrowse -noautoopen -mountpoint "$mnt" -quiet
trap 'hdiutil detach "$mnt" -quiet' EXIT
app="$mnt/Kyomei.app"
./scripts/verify-app.sh "$app" "$VERSION"
codesign --verify --deep --strict --all-architectures "$app"
archs=" $(lipo -archs "$app/Contents/MacOS/Kyomei") "
[[ "$archs" == *" arm64 "* && "$archs" == *" x86_64 "* ]]
plist="$app/Contents/Info.plist"
test "$(plutil -extract CFBundleVersion raw "$plist")" = "$VERSION"
test "$(plutil -extract SUPublicEDKey raw "$plist")" = "${SPARKLE_PUBLIC_KEY:?}"
test "$(plutil -extract SUFeedURL raw "$plist")" = "https://github.com/$GITHUB_REPOSITORY/releases/latest/download/appcast.xml"
for target in "$app" "$app/Contents/PlugIns/KyomeiWidget.appex"; do
  resources="$target/Contents/Resources/ko.lproj"
  test -s "$resources/Localizable.strings"
  plutil -lint "$resources/Localizable.strings" "$resources/InfoPlist.strings"
done
cat > build/dist/RELEASE_NOTES.md <<NOTES
## 릴리즈 요약

### Changes
- 원본 Kyōmei $UPSTREAM_TAG 변경 사항을 한국어 포크 ${VERSION}에 반영했습니다.
- 한국어 앱 및 위젯과 이 포크의 자동 업데이트 기능을 포함합니다.
---
[원본 변경 내용](https://github.com/kakushindev/kyomei-core/releases/tag/$UPSTREAM_TAG)

### 주의 사항

- Apple 공증을 받지 않아 처음 실행할 때 macOS가 앱을 차단할 수 있습니다.
NOTES
