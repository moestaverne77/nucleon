#!/bin/bash
# Baut Nucleon, signiert mit „Developer ID Application“, notarisiert und legt ein GitHub-Release an.
#
#   scripts/release.sh 0.2.0 "Kurzbeschreibung"
#   scripts/release.sh --dry-run 0.2.0      Probelauf: baut, signiert, notarisiert und packt, aber kein Commit, Tag, Push, Release
#
# Einmalig pro Mac (siehe docs/RELEASE.md): Developer-ID-Zertifikat im Schlüsselbund, Notar-Profil
#   xcrun notarytool store-credentials regal-notary --apple-id DEINE@APPLE-ID --team-id 64L64HAPWZ
# und `brew install gh xcodegen`, `gh auth login`.
set -euo pipefail
cd "$(dirname "$0")/.."

DRY_RUN=0
ARGS=()
for arg in "$@"; do
  case "$arg" in
    --dry-run|-n) DRY_RUN=1 ;;
    *) ARGS+=("$arg") ;;
  esac
done
VERSION="${ARGS[0]:-}"
NOTES="${ARGS[1]:-Nucleon $VERSION}"
TEAM_ID="${TEAM_ID:-64L64HAPWZ}"
NOTARY_PROFILE="${NOTARY_PROFILE:-regal-notary}"    # gehört zum Konto, nicht zur App
SCHEME="Nucleon"
APP="Nucleon"

[ -n "$VERSION" ] || { echo "Aufruf: scripts/release.sh [--dry-run] <Version> [\"Notizen\"]"; exit 1; }
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Version im Format 1.2.3 angeben."; exit 1; }
TAG="v$VERSION"

echo "▸ Voraussetzungen prüfen"
TOOLS=(xcodegen xcodebuild codesign)
[ "$DRY_RUN" = 1 ] || TOOLS+=(gh)
for tool in "${TOOLS[@]}"; do
  command -v "$tool" >/dev/null || { echo "Fehlt: $tool"; exit 1; }
done
[ -z "$(git status --porcelain)" ] || { echo "Ungesicherte Änderungen: erst committen."; git status --short; exit 1; }
if [ "$DRY_RUN" = 0 ]; then
  git rev-parse "$TAG" >/dev/null 2>&1 && { echo "Tag $TAG gibt es schon: höhere Version nehmen."; exit 1; }
  gh release view "$TAG" >/dev/null 2>&1 && { echo "Release $TAG gibt es schon: höhere Version nehmen."; exit 1; }
else
  echo "  PROBELAUF: es wird nichts committet, getaggt, gepusht oder veröffentlicht."
fi

IDENTITY="$(security find-identity -v -p codesigning | grep 'Developer ID Application' | grep "($TEAM_ID)" | head -1 | sed -E 's/.*"(.*)".*/\1/')"
[ -n "$IDENTITY" ] || { echo "Kein „Developer ID Application“-Zertifikat für Team $TEAM_ID im Schlüsselbund."; exit 1; }
echo "  Signatur: $IDENTITY"

# Bricht etwas ab, wird die geänderte project.yml wieder zurückgesetzt.
RELEASE_DONE=0
cleanup() {
  if [ "$RELEASE_DONE" != 1 ]; then
    git checkout -- project.yml 2>/dev/null || true
    echo "✗ Abgebrochen. project.yml wurde zurückgesetzt."
  fi
}
trap cleanup EXIT

echo "▸ Versionsnummern setzen"
BUILD="$(grep -E '^\s*CURRENT_PROJECT_VERSION:' project.yml | head -1 | sed -E 's/[^0-9]*([0-9]+).*/\1/')"
BUILD=$((BUILD + 1))
perl -pi -e "s/^(\s*MARKETING_VERSION:).*/\$1 \"$VERSION\"/; s/^(\s*CURRENT_PROJECT_VERSION:).*/\$1 \"$BUILD\"/" project.yml

echo "▸ Xcode-Projekt erzeugen und bauen (arm64 + x86_64)"
xcodegen generate
rm -rf build dist
xcodebuild -project Nucleon.xcodeproj -scheme "$SCHEME" -configuration Release \
  -derivedDataPath build -destination 'generic/platform=macOS' \
  ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO \
  CODE_SIGNING_ALLOWED=NO CODE_SIGN_IDENTITY="" \
  build | tail -n 5
mkdir -p dist
cp -R "build/Build/Products/Release/$APP.app" "dist/$APP.app"

echo "▸ Signieren (Developer ID, Hardened Runtime, Zeitstempel)"
codesign --force --options runtime --timestamp --sign "$IDENTITY" "dist/$APP.app"
codesign --verify --deep --strict --verbose=2 "dist/$APP.app"

echo "▸ Notarisieren (dauert meist 1 bis 5 Minuten)"
ditto -c -k --keepParent "dist/$APP.app" "dist/notarize.zip"
xcrun notarytool submit "dist/notarize.zip" --keychain-profile "$NOTARY_PROFILE" --wait
rm "dist/notarize.zip"
xcrun stapler staple "dist/$APP.app"
xcrun stapler validate "dist/$APP.app"

echo "▸ Gatekeeper prüfen"
spctl --assess --type execute --verbose=2 "dist/$APP.app"

echo "▸ ZIP und DMG erstellen"
ZIP="dist/$APP-$VERSION.zip"
DMG="dist/$APP-$VERSION.dmg"
ditto -c -k --keepParent "dist/$APP.app" "$ZIP"
STAGE="$(mktemp -d)"
cp -R "dist/$APP.app" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname "$APP" -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null
rm -rf "$STAGE"
codesign --force --timestamp --sign "$IDENTITY" "$DMG"
(cd dist && shasum -a 256 "$APP-$VERSION.zip" "$APP-$VERSION.dmg" > SHA256SUMS.txt)

if [ "$DRY_RUN" = 1 ]; then
  git checkout -- project.yml       # Versionsnummern zurücksetzen
  RELEASE_DONE=1
  echo "✓ Probelauf fertig. Ergebnis liegt in dist/ (ZIP, DMG, Prüfsummen); nichts wurde veröffentlicht."
  exit 0
fi

echo "▸ Version committen, pushen, Release anlegen"
git add project.yml
git commit -q -m "Version $VERSION"
RELEASE_DONE=1
git tag "$TAG"
git push origin HEAD "$TAG"
gh release create "$TAG" "$ZIP" "$DMG" dist/SHA256SUMS.txt --title "$APP $VERSION" --notes "$NOTES"

echo "✓ Fertig: $(gh release view "$TAG" --json url -q .url)"
