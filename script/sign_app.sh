#!/usr/bin/env bash
# Deep-signs a staged app bundle with a Developer ID Application certificate:
# every nested Mach-O (helpers, plugins) first, then the app, all with Hardened Runtime.
# Does not notarize. usage: script/sign_app.sh <app-bundle> [identity]
set -euo pipefail

APP="${1:?path to app bundle}"
IDENTITY="${2:-Developer ID Application: Siveesh Kodapully (MURZTM33SD)}"

if ! security find-identity -v -p codesigning | grep -q "$IDENTITY"; then
  echo "Signing identity not found in keychain: $IDENTITY" >&2
  exit 1
fi

# Sign nested code first (deepest paths first), then the main executable bundle.
while IFS= read -r item; do
  if file "$item" | grep -q "Mach-O"; then
    /usr/bin/codesign --force --sign "$IDENTITY" --options runtime --timestamp "$item"
  fi
done < <(find "$APP/Contents" -type f \( -perm -u+x -o -name '*.so' -o -name '*.dylib' \) | awk '{print length, $0}' | sort -rn | cut -d' ' -f2-)

/usr/bin/codesign --force --sign "$IDENTITY" --options runtime --timestamp "$APP"

/usr/bin/codesign --verify --deep --strict --verbose=2 "$APP"
/usr/bin/codesign --display --verbose=2 "$APP" 2>&1 | grep -E "Authority|TeamIdentifier|flags|Timestamp"
echo "Signed (not notarized): $APP"
