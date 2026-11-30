#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_BUNDLE="$ROOT_DIR/dist/SK Origami.app"
TOOLS_DIR="$APP_BUNDLE/Contents/Resources/Tools/darwin-arm64"
RESOURCES_DIR="$APP_BUNDLE/Contents/Resources"

required_tools=(7zz 7z.so unar lsar tnef)

if [[ ! -d "$APP_BUNDLE" ]]; then
  echo "Missing staged app bundle: $APP_BUNDLE"
  exit 1
fi

for icon_resource in AppIcon.icns Assets.car AppIcon.icon icon.json; do
  case "$icon_resource" in
    icon.json)
      path="$RESOURCES_DIR/AppIcon.icon/icon.json"
      ;;
    *)
      path="$RESOURCES_DIR/$icon_resource"
      ;;
  esac

  if [[ ! -e "$path" ]]; then
    echo "Missing app icon resource in app bundle: $path"
    exit 1
  fi
done

for tool in "${required_tools[@]}"; do
  path="$TOOLS_DIR/$tool"
  if [[ ! -f "$path" ]]; then
    echo "Missing bundled helper in app bundle: $path"
    exit 1
  fi

  if [[ "$tool" != "7z.so" && ! -x "$path" ]]; then
    echo "Bundled helper is not executable: $path"
    exit 1
  fi

  resolved="$(realpath "$path")"
  case "$resolved" in
    "$APP_BUNDLE"/Contents/Resources/Tools/darwin-arm64/*)
      ;;
    *)
      echo "Bundled helper resolves outside the app bundle: $path"
      echo "$resolved"
      exit 1
      ;;
  esac
done

for resource in Help.md AboutLogo1.png AboutLogo2.png; do
  if [[ ! -s "$RESOURCES_DIR/$resource" ]]; then
    echo "Missing resource in app bundle: $resource"
    exit 1
  fi
done

for template in Z9 Z8 Z6III; do
  if [[ ! -s "$RESOURCES_DIR/NefTemplates/$template.NEF" ]]; then
    echo "Missing embedded NEF template: $template"
    exit 1
  fi
done

# Every Mach-O must only link system libraries or libraries inside the bundle.
# A library's own install name (otool -D) is not a dependency, so it is excluded.
while IFS= read -r macho; do
  if ! file "$macho" | grep -q "Mach-O"; then
    continue
  fi
  self_id="$(otool -D "$macho" 2>/dev/null | tail -n +2 || true)"
  external="$(otool -L "$macho" | tail -n +2 | awk '{print $1}' | grep -v -x -F -e "${self_id:-/nonexistent}" | grep -v -E '^(/usr/lib/|/System/Library/|@rpath/|@executable_path/|@loader_path/)' || true)"
  if [[ -n "$external" ]]; then
    echo "Non-embedded dependency in $macho:"
    echo "$external"
    exit 1
  fi
done < <(find "$APP_BUNDLE/Contents" -type f \( -perm -u+x -o -name '*.so' -o -name '*.dylib' \))

if find "$APP_BUNDLE/Contents" -type l | grep -q .; then
  echo "App bundle contains symlinks; bundled helpers must be copied, not linked."
  find "$APP_BUNDLE/Contents" -type l
  exit 1
fi

if grep -RIl "$ROOT_DIR" "$APP_BUNDLE" >/dev/null 2>&1; then
  echo "App bundle contains a literal project path:"
  grep -RIl "$ROOT_DIR" "$APP_BUNDLE" 2>/dev/null
  exit 1
fi

echo "App bundle helper and icon checks passed."
