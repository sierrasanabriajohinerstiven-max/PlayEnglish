#!/usr/bin/env bash
# Empaqueta MotoStith para producción en Linux (lo usa GitHub Actions; también sirve a mano).
# Genera en build/ lo mismo que tools/publicar.ps1: Windows, Android, servidor Linux y versión web.
#
# Variables:
#   GODOT                  ruta del ejecutable de Godot (por defecto: godot)
#   SIN_ANDROID=1          no exporta el APK
#   VERSION_CODE=N         versionCode de Android (en CI: número de ejecución + 100)
#   BUILD_DIR=ruta        carpeta de salida (por defecto build/)
#   GODOT_ANDROID_KEYSTORE_RELEASE_PATH / _USER / _PASSWORD   firma del APK
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
GODOT="${GODOT:-godot}"
BUILD="${BUILD_DIR:-$ROOT/build}"
VERSION="$(sed -n 's/^version\/name="\(.*\)"/\1/p' export_presets.cfg | head -1)"

if [ -n "${VERSION_CODE:-}" ]; then
  sed -i "s/^version\/code=.*/version\/code=${VERSION_CODE}/" export_presets.cfg
fi

rm -rf "$BUILD"
mkdir -p "$BUILD/windows" "$BUILD/android" "$BUILD/server" "$BUILD/web/downloads" "$BUILD/web/jugar"

exportar() {
  local preset="$1" ruta="$2"
  echo "== Exportando $preset"
  "$GODOT" --headless --path "$ROOT" --export-release "$preset" "$ruta" 2>&1 | grep -iE "^ERROR|SCRIPT ERROR|failed" || true
  [ -s "$ruta" ] || { echo "No se generó $ruta" >&2; exit 1; }
}

"$GODOT" --headless --path "$ROOT" --import --quit >/dev/null 2>&1 || true

exportar "Windows Desktop" "$BUILD/windows/MotoStith.exe"
exportar "Servidor dedicado (Linux)" "$BUILD/server/motostith_server.x86_64"
exportar "Web" "$BUILD/web/jugar/index.html"
find "$BUILD/web/jugar" -name "*.import" -delete

( cd "$BUILD/windows" && zip -q -r "$BUILD/web/downloads/MotoStith-Windows.zip" . )
WIN="$BUILD/web/downloads/MotoStith-Windows.zip"
INFO="{\"version\":\"$VERSION\",\"windows\":{\"size\":$(stat -c %s "$WIN"),\"sha256\":\"$(sha256sum "$WIN" | cut -d' ' -f1)\"}"

if [ -z "${SIN_ANDROID:-}" ]; then
  : "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:?falta la ruta del keystore}"
  : "${GODOT_ANDROID_KEYSTORE_RELEASE_USER:?falta el alias del keystore}"
  : "${GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD:?falta la contraseña del keystore}"
  export GODOT_ANDROID_KEYSTORE_RELEASE_PATH GODOT_ANDROID_KEYSTORE_RELEASE_USER GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
  exportar "Android" "$BUILD/android/MotoStith.apk"
  cp "$BUILD/android/MotoStith.apk" "$BUILD/web/downloads/MotoStith.apk"
  APK="$BUILD/web/downloads/MotoStith.apk"
  INFO="$INFO,\"android\":{\"size\":$(stat -c %s "$APK"),\"sha256\":\"$(sha256sum "$APK" | cut -d' ' -f1)\"}"
fi

printf '%s}\n' "$INFO" > "$BUILD/web/downloads/info.json"
cp "$ROOT/web/index.html" "$BUILD/web/index.html"
echo "Paquete listo en $BUILD (versión $VERSION)"
