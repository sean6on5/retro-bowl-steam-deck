#!/usr/bin/env bash
# Builds Retro_Bowl_Ultimate-x86_64.AppImage in ./dist. Needs curl, file and unzip or bsdtar.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
ELECTRON_VERSION="45.8.2"
ELECTRON_SHA256="fac4e412c83c71d4fe78c098aba46486db84e76e7511bce28dfe914ee2c737a3"
out="$here/dist"
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$out" "$work/AppDir/runtime"

curl -fL --retry 3 -o "$work/electron.zip" "https://github.com/electron/electron/releases/download/v${ELECTRON_VERSION}/electron-v${ELECTRON_VERSION}-linux-x64.zip"
echo "$ELECTRON_SHA256  $work/electron.zip" | sha256sum -c -
curl -fL --retry 3 -o "$work/appimagetool" "https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-x86_64.AppImage"
curl -fL --retry 3 -o "$work/type2-runtime" "https://github.com/AppImage/type2-runtime/releases/download/continuous/runtime-x86_64"
chmod +x "$work/appimagetool"

cd "$work/AppDir"
if command -v bsdtar >/dev/null; then bsdtar -xf ../electron.zip -C runtime; else unzip -q ../electron.zip -d runtime; fi
find runtime/locales -type f ! -name 'en-US.pak' -delete
rm -f runtime/resources/default_app.asar runtime/chrome-sandbox
mkdir runtime/resources/app
cp "$here"/{main.js,preload.js,updater.js,loading.html,package.json,icon.png} runtime/resources/app/
cp "$here/icon.png" retro-bowl-ultimate.png
cp "$here/icon.png" .DirIcon
cp "$here/retro-bowl-ultimate.desktop" .
install -m 755 "$here/AppRun" AppRun
chmod -R a+rX .

ARCH=x86_64 "$work/appimagetool" --appimage-extract-and-run --no-appstream --runtime-file "$work/type2-runtime" \
  "$work/AppDir" "$out/Retro_Bowl_Ultimate-x86_64.AppImage"
(cd "$out" && sha256sum Retro_Bowl_Ultimate-x86_64.AppImage | tee Retro_Bowl_Ultimate-x86_64.AppImage.sha256)
