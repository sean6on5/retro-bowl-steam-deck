// Downloads the mod from its own repo. No game files ship in the AppImage.
const { spawn } = require("child_process");
const fs = require("fs");
const path = require("path");

const URL = process.env.RBU_GAME_URL || "https://github.com/jaxsonbunch/retro-bowl-modded/archive/HEAD.tar.gz";

module.exports = function updater(root) {
  const game = path.join(root, "game");
  const next = path.join(root, "game.next");
  const old = path.join(root, "game.old");
  const work = path.join(root, "work");
  const etag = path.join(root, "etag");
  const children = new Set();
  const rm = (p) => fs.rmSync(p, { recursive: true, force: true });
  const valid = (p) => fs.existsSync(path.join(p, "index.html"));

  function run(command, args) {
    return new Promise((resolve, reject) => {
      const child = spawn(command, args, { stdio: ["ignore", "ignore", "pipe"] });
      let error = "";
      children.add(child);
      child.stderr.on("data", (d) => { error = (error + d).slice(-500); });
      child.on("error", (e) => { children.delete(child); reject(e); });
      child.on("close", (code) => {
        children.delete(child);
        code === 0 ? resolve() : reject(new Error(error.trim() || `${command} failed (${code})`));
      });
    });
  }

  // Swap in an update fetched during an earlier session.
  function apply() {
    fs.mkdirSync(root, { recursive: true });
    if (valid(next)) {
      rm(old);
      if (fs.existsSync(game)) fs.renameSync(game, old);
      fs.renameSync(next, game);
    } else if (!valid(game) && valid(old)) {
      rm(game);
      fs.renameSync(old, game);
    }
    rm(old);
    return valid(game);
  }

  // Resolves true when a new version is waiting for apply().
  async function fetchLatest(onProgress = () => {}) {
    rm(work);
    fs.mkdirSync(path.join(work, "src"), { recursive: true });
    const archive = path.join(work, "game.tar.gz");
    const newTag = path.join(work, "etag");
    const args = ["-fsSL", "--retry", "2", "--connect-timeout", "15", "--speed-limit", "1000", "--speed-time", "30",
      "--etag-save", newTag, "-o", archive];
    if ((valid(game) || valid(next)) && fs.existsSync(etag)) args.push("--etag-compare", etag);
    const timer = setInterval(() => {
      try { onProgress(fs.statSync(archive).size); } catch {}
    }, 300);
    try {
      await run("curl", [...args, URL]);
      // Nothing is written when the server says the files haven't changed.
      if (!fs.existsSync(archive) || !fs.statSync(archive).size) return false;
      onProgress(-1);
      await run("tar", ["-xzf", archive, "-C", path.join(work, "src"), "--strip-components=1"]);
      const fresh = path.join(work, "src", "retro-bowl-ultimate", "game");
      if (!valid(fresh)) throw new Error("The mod's folder layout has changed");
      rm(next);
      fs.renameSync(fresh, next);
      if (fs.existsSync(newTag)) fs.renameSync(newTag, etag);
      return true;
    } finally {
      clearInterval(timer);
      rm(work);
    }
  }

  return { game, apply, fetchLatest, stop: () => children.forEach((c) => c.kill()) };
};
