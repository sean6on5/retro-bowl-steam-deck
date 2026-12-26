#!/usr/bin/env bash
# Installs Retro Bowl Ultimate as a standalone app on Steam Deck (no root needed).
#   Install or update:  bash install-retro-bowl.sh
#   Remove (keeps saves): bash install-retro-bowl.sh --uninstall
set -euo pipefail

ELECTRON_VERSION="45.8.2"
ELECTRON_SHA256="fac4e412c83c71d4fe78c098aba46486db84e76e7511bce28dfe914ee2c737a3"
ELECTRON_URL="https://github.com/electron/electron/releases/download/v${ELECTRON_VERSION}/electron-v${ELECTRON_VERSION}-linux-x64.zip"
GAME_URL="https://github.com/jaxsonbunch/retro-bowl-modded/archive/HEAD.tar.gz"

APP="$HOME/.local/share/retro-bowl-ultimate"
SAVES="$HOME/.config/retro-bowl-ultimate"
DESKTOP="$HOME/.local/share/applications/retro-bowl-ultimate.desktop"

if [ "${1:-}" = "--uninstall" ]; then
  rm -rf -- "$APP"
  rm -f -- "$DESKTOP"
  echo "Removed. Your saves are still in $SAVES"
  exit 0
fi

[ "$(uname -m)" = "x86_64" ] || { echo "This needs a 64-bit x86 machine, such as a Steam Deck."; exit 1; }

mkdir -p "$APP" "$(dirname "$DESKTOP")"
TMP="$(mktemp -d "$APP/.tmp.XXXXXX")"
trap 'rm -rf -- "$TMP"' EXIT

if [ "$(cat "$APP/runtime/version" 2>/dev/null || true)" != "$ELECTRON_VERSION" ]; then
  echo "Downloading the app runtime (about 120 MB)..."
  curl -fL --retry 3 --progress-bar -o "$TMP/runtime.zip" "$ELECTRON_URL"
  echo "$ELECTRON_SHA256  $TMP/runtime.zip" | sha256sum -c --quiet -
  mkdir "$TMP/runtime"
  if command -v bsdtar >/dev/null; then bsdtar -xf "$TMP/runtime.zip" -C "$TMP/runtime"
  else unzip -q "$TMP/runtime.zip" -d "$TMP/runtime"; fi
  chmod +x "$TMP/runtime/electron"
  echo -n "$ELECTRON_VERSION" > "$TMP/runtime/version"
  rm -rf -- "$APP/runtime"
  mv "$TMP/runtime" "$APP/runtime"
fi

echo "Downloading the latest game files..."
curl -fL --retry 3 --progress-bar -o "$TMP/game.tar.gz" "$GAME_URL"
mkdir "$TMP/src" "$TMP/app"
tar -xzf "$TMP/game.tar.gz" -C "$TMP/src" --strip-components=1
[ -f "$TMP/src/retro-bowl-ultimate/game/index.html" ] || { echo "The game's folder layout changed upstream; nothing was replaced."; exit 1; }
mv "$TMP/src/retro-bowl-ultimate/game" "$TMP/app/game"

cat > "$TMP/app/package.json" <<'EOF'
{ "name": "retro-bowl-ultimate", "productName": "Retro Bowl Ultimate", "version": "1.0.0", "main": "main.js" }
EOF

cat > "$TMP/app/preload.js" <<'EOF'
// Steam's Exit button kills the app, which the game would report as a crash:
// a popup a controller can't dismiss, and reduced graphics from then on.
try { localStorage.removeItem("rbc27-crash-hb"); } catch {}
EOF

cat > "$TMP/app/main.js" <<'EOF'
const { app, BrowserWindow, protocol, net, session, Menu } = require("electron");
const path = require("path");
const fs = require("fs");
const { pathToFileURL } = require("url");

const GAME = path.join(__dirname, "game");
// Fixed origin: the browser storage that holds the saves is tied to it.
const START = "app://localhost/index.html";

app.setPath("userData", path.join(app.getPath("appData"), "retro-bowl-ultimate"));
app.commandLine.appendSwitch("ignore-gpu-blocklist");
protocol.registerSchemesAsPrivileged([{
  scheme: "app",
  privileges: { standard: true, secure: true, supportFetchAPI: true, corsEnabled: true, stream: true },
}]);

if (!app.requestSingleInstanceLock()) app.quit();
else app.whenReady().then(() => {
  Menu.setApplicationMenu(null);

  protocol.handle("app", (request) => {
    let file;
    try {
      const name = decodeURIComponent(new URL(request.url).pathname);
      file = path.join(GAME, name.endsWith("/") ? name + "index.html" : name);
    } catch { return new Response("Bad request", { status: 400 }); }
    if (!file.startsWith(GAME + path.sep) || !fs.existsSync(file) || !fs.statSync(file).isFile())
      return new Response("Not found", { status: 404 });
    return net.fetch(pathToFileURL(file).href);
  });

  // The game is fully local, so it gets no internet access.
  session.defaultSession.webRequest.onBeforeRequest(
    { urls: ["http://*/*", "https://*/*", "ws://*/*", "wss://*/*"] },
    (details, done) => done({ cancel: true }));

  // Exported saves go straight to Downloads; file dialogs are awkward in Gaming Mode.
  session.defaultSession.on("will-download", (event, item) => {
    const { name, ext } = path.parse(path.basename(item.getFilename()));
    const dir = app.getPath("downloads");
    let target = path.join(dir, name + ext);
    for (let n = 1; fs.existsSync(target); n++) target = path.join(dir, `${name}-${n}${ext}`);
    item.setSavePath(target);
  });

  const win = new BrowserWindow({
    width: 1280, height: 800, fullscreen: true, backgroundColor: "#3b2850",
    title: "Retro Bowl Ultimate", icon: path.join(GAME, "icons/icon-512.png"),
    webPreferences: {
      preload: path.join(__dirname, "preload.js"),
      sandbox: true, contextIsolation: true, nodeIntegration: false,
      autoplayPolicy: "no-user-gesture-required", backgroundThrottling: false,
    },
  });
  win.webContents.setWindowOpenHandler(() => ({ action: "deny" }));
  win.webContents.on("will-navigate", (event) => {
    if (!event.url.startsWith("app://localhost/")) event.preventDefault();
  });
  win.webContents.on("before-input-event", (event, input) => {
    if (input.type === "keyDown" && input.key === "F11") {
      win.setFullScreen(!win.isFullScreen());
      event.preventDefault();
    }
  });
  win.webContents.on("render-process-gone", (event, details) => {
    if (details.reason !== "clean-exit") win.reload();
  });
  // Write saves to disk often, so a force-close can't lose progress.
  setInterval(() => session.defaultSession.flushStorageData(), 2000);
  win.loadURL(START);
});

app.on("window-all-closed", () => app.quit());
EOF

cat > "$TMP/run.sh" <<'EOF'
#!/usr/bin/env bash
# Steam injects its own libraries into shortcuts, which can break Electron.
unset LD_PRELOAD LD_LIBRARY_PATH ELECTRON_RUN_AS_NODE
here="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
flags=(--ozone-platform=x11)
# Keep the browser sandbox wherever the system allows it.
unshare -Ur true 2>/dev/null && flags+=(--disable-setuid-sandbox) || flags+=(--no-sandbox)
exec "$here/runtime/electron" "${flags[@]}" "$here/app" "$@"
EOF
chmod +x "$TMP/run.sh"

rm -rf -- "$APP/app"
mv "$TMP/app" "$APP/app"
mv "$TMP/run.sh" "$APP/run.sh"

FIRST=1; [ -f "$DESKTOP" ] && FIRST=0
cat > "$DESKTOP" <<EOF
[Desktop Entry]
Type=Application
Name=Retro Bowl Ultimate
Exec="$APP/run.sh"
Icon=$APP/app/game/icons/icon-512.png
Categories=Game;
Terminal=false
EOF
chmod +x "$DESKTOP"

echo
if [ "$FIRST" = 0 ]; then
  echo "Updated. Your saves were not touched."
elif command -v steamos-add-to-steam >/dev/null && steamos-add-to-steam "$DESKTOP"; then
  echo "Installed and sent to Steam. Look under Library > Non-Steam."
else
  echo "Installed. To add it to Steam: Games > Add a Non-Steam Game > Retro Bowl Ultimate."
fi
