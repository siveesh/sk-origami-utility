#!/usr/bin/env bash
# Rebuilds vendor/dcmtk (static arm64 libs + headers) from a DCMTK 3.7.1 source tree.
# Dev-time only. The app itself never touches the network.
# usage: script/build_dcmtk.sh /path/to/dcmtk-DCMTK-3.7.1
set -euo pipefail
SRC="${1:?path to DCMTK source tree}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD="$(mktemp -d)"
cmake -G "Unix Makefiles" -S "$SRC" -B "$BUILD" -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF \
  -DBUILD_APPS=OFF -DDCMTK_WITH_OPENSSL=OFF -DDCMTK_WITH_TIFF=OFF -DDCMTK_WITH_PNG=OFF \
  -DDCMTK_WITH_XML=OFF -DDCMTK_WITH_ICONV=OFF -DDCMTK_WITH_ICU=OFF -DDCMTK_WITH_SNDFILE=OFF \
  -DDCMTK_WITH_WRAP=OFF -DDCMTK_WITH_ZLIB=ON -DDCMTK_DEFAULT_DICT=builtin \
  -DDCMTK_ENABLE_PRIVATE_TAGS=OFF -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET=14.0
cmake --build "$BUILD" -j 10 --target dcmdata dcmjpeg dcmjpls dcmimage dcmimgle ofstd oflog
V="$ROOT/vendor/dcmtk"
rm -rf "$V"; mkdir -p "$V/lib" "$V/include/dcmtk"
cp "$BUILD"/lib/*.a "$V/lib/"
for m in ofstd oflog oficonv dcmdata dcmimgle dcmimage dcmjpeg dcmjpls; do
  [ -d "$SRC/$m/include/dcmtk" ] && cp -R "$SRC/$m/include/dcmtk/." "$V/include/dcmtk/"
done
cp -R "$BUILD/config/include/dcmtk/." "$V/include/dcmtk/"
cp "$SRC/COPYRIGHT" "$ROOT/Licenses/DCMTK-COPYRIGHT.txt"
echo "DCMTK 3.7.1 (https://github.com/DCMTK/dcmtk, tag DCMTK-3.7.1)" > "$V/VERSION"
rm -rf "$BUILD"
