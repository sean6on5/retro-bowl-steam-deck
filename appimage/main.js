const { app, BrowserWindow, protocol, net, session, Menu } = require("electron");
const path = require("path");
const fs = require("fs");
const { pathToFileURL } = require("url");

const data = process.env.XDG_DATA_HOME || path.join(app.getPath("home"), ".local/share");
const updater = require("./updater")(path.join(data, "retro-bowl-ultimate-appimage"));
const GAME = updater.game;
// Fixed origin and folder: saves are tied to them, and shared with the script install.
const START = "app://localhost/index.html";

app.setPath("userData", path.join(app.getPath("appData"), "retro-bowl-ultimate"));
app.commandLine.appendSwitch("ignore-gpu-blocklist");
protocol.registerSchemesAsPrivileged([{
  scheme: "app",
  privileges: { standard: true, secure: true, supportFetchAPI: true, corsEnabled: true, stream: true },
}]);

function serveGame(request) {
  let file;
  try {
    const name = decodeURIComponent(new URL(request.url).pathname);
    file = path.join(GAME, name.endsWith("/") ? name + "index.html" : name);
  } catch { return new Response("Bad request", { status: 400 }); }
  if (!file.startsWith(GAME + path.sep) || !fs.existsSync(file) || !fs.statSync(file).isFile())
    return new Response("Not found", { status: 404 });
  return net.fetch(pathToFileURL(file).href);
}

async function firstDownload(win) {
  await win.loadFile(path.join(__dirname, "loading.html"));
  const say = (text) => win.isDestroyed() ? null : win.webContents
    .executeJavaScript(`document.getElementById("status").textContent = ${JSON.stringify(text)}`).catch(() => {});
  while (!win.isDestroyed()) {
    try {
      await updater.fetchLatest((bytes) => say(bytes < 0 ? "Unpacking..." : `${Math.round(bytes / 1e6)} MB downloaded`));
      if (updater.apply()) return;
      throw new Error("The download was incomplete");
    } catch (error) {
      console.error("Download failed:", error.message);
      say("Couldn't download. Check your internet. Retrying...");
      await new Promise((resolve) => setTimeout(resolve, 8000));
    }
  }
}

async function start() {
  Menu.setApplicationMenu(null);
  protocol.handle("app", serveGame);

  // Pages get no internet access; only the updater, outside the page, does.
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
    title: "Retro Bowl Ultimate", icon: path.join(__dirname, "icon.png"),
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

  const installed = updater.apply();
  if (!installed) await firstDownload(win);
  if (win.isDestroyed()) return;
  win.loadURL(START);
  // Fetch any newer version quietly; it is used from the next launch.
  if (installed) setTimeout(() => updater.fetchLatest()
    .then((found) => console.log(found ? "Update ready for next launch" : "Game is up to date"))
    .catch((error) => console.log("Update check skipped:", error.message)), 5000);
}

app.on("window-all-closed", () => app.quit());
app.on("will-quit", () => updater.stop());
if (!app.requestSingleInstanceLock()) app.quit();
else app.whenReady().then(start);
