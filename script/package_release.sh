#!/usr/bin/env bash
set -euo pipefail

APP_NAME="SK Origami"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
RELEASE_DIR="$DIST_DIR/releases"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
VERSION="${1:-0.4.0}"
export APP_VERSION="$VERSION"
export APP_BUILD="${APP_BUILD:-${VERSION//./}}"
# SIGN_IDENTITY: Developer ID Application identity; "-" falls back to ad-hoc signing.
SIGN_IDENTITY="${SIGN_IDENTITY:-Developer ID Application: Siveesh Kodapully (MURZTM33SD)}"
INSTALLER_IDENTITY="${INSTALLER_IDENTITY:-Developer ID Installer: Siveesh Kodapully (MURZTM33SD)}"

cd "$ROOT_DIR"
bash "$ROOT_DIR/script/verify_bundled_tools.sh"
swift build -c release
BUILD_BINARY="$(swift build -c release --show-bin-path)/$APP_NAME"

bash "$ROOT_DIR/script/stage_app_bundle.sh" "$BUILD_BINARY" "$APP_BUNDLE"
bash "$ROOT_DIR/script/verify_app_bundle.sh"

if [[ "$SIGN_IDENTITY" == "-" ]]; then
  find "$APP_BUNDLE/Contents" -type f \( -perm -u+x -o -name "*.so" \) -print0 | while IFS= read -r -d '' item; do
    if file "$item" | grep -q "Mach-O"; then
      /usr/bin/codesign --force --sign - --timestamp=none "$item"
    fi
  done
  /usr/bin/codesign --force --deep --sign - --timestamp=none "$APP_BUNDLE"
else
  bash "$ROOT_DIR/script/sign_app.sh" "$APP_BUNDLE" "$SIGN_IDENTITY"
fi
/usr/bin/codesign --verify --deep --strict "$APP_BUNDLE"

rm -rf "$RELEASE_DIR"
mkdir -p "$RELEASE_DIR"

/usr/bin/ditto -c -k --keepParent "$APP_BUNDLE" "$RELEASE_DIR/SK-Origami-$VERSION-macOS-arm64.zip"

rm -f "$RELEASE_DIR/SK-Origami-$VERSION-macOS-arm64.dmg"
/usr/bin/hdiutil create \
  -volname "$APP_NAME" \
  -srcfolder "$APP_BUNDLE" \
  -ov \
  -format UDZO \
  "$RELEASE_DIR/SK-Origami-$VERSION-macOS-arm64.dmg"
if [[ "$SIGN_IDENTITY" != "-" ]]; then
  /usr/bin/codesign --force --sign "$SIGN_IDENTITY" --timestamp "$RELEASE_DIR/SK-Origami-$VERSION-macOS-arm64.dmg"
fi

rm -f "$RELEASE_DIR/SK-Origami-$VERSION-macOS-arm64.pkg"
PKG_SIGN_ARGS=()
if [[ "$SIGN_IDENTITY" != "-" ]]; then
  PKG_SIGN_ARGS=(--sign "$INSTALLER_IDENTITY" --timestamp)
fi
/usr/bin/productbuild "${PKG_SIGN_ARGS[@]}" \
  --component "$APP_BUNDLE" /Applications \
  "$RELEASE_DIR/SK-Origami-$VERSION-macOS-arm64.pkg"

(
  cd "$RELEASE_DIR"
  shasum -a 256 SK-Origami-"$VERSION"-macOS-arm64.zip \
    SK-Origami-"$VERSION"-macOS-arm64.dmg \
    SK-Origami-"$VERSION"-macOS-arm64.pkg > SHA256SUMS.txt
)
echo "Release artifacts written to $RELEASE_DIR"
