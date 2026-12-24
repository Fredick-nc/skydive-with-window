// The program that shows the agent's desktop in a window. The command puts it in place, opens it and ends it.
const { execFileSync, spawnSync } = require("node:child_process");
const { existsSync, readFileSync, renameSync, rmSync } = require("node:fs");
const { join } = require("node:path");

const id = "io.github.fredick-nc.skydive-window";
const packed = join(__dirname, "..", "Skydive Window.app");
// The agent's account can only open it there.
const installed = "/Applications/Skydive Window.app";
const mine = ["-U", String(process.getuid()), "-x", "SkydiveWindow"];

const exists = () => existsSync(installed);
const isOpen = () => spawnSync("pgrep", mine).status === 0;
const resource = (name) => join(exists() ? installed : packed, "Contents/Resources", name);

/** The program carries the signature of the whole app, so it differs whenever anything does. */
const program = (app) => join(app, "Contents/MacOS/SkydiveWindow");
const isCurrent = () =>
  existsSync(program(installed)) && readFileSync(program(installed)).equals(readFileSync(program(packed)));

/** The agent's programs pause until the app is back. Asking it with AppleScript would need a permission. */
function quit() {
  spawnSync("pkill", mine);
  while (isOpen()) spawnSync("sleep", ["0.1"]);
}

/** Without this the switch in System Settings stays on, but belongs to a version that is gone. */
const forgetPermission = () => spawnSync("tccutil", ["reset", "Accessibility", id]);

function install() {
  // Complete before it takes the old one's place: the program on the agent's desktop starts it at once.
  const copy = `${installed}.new`;
  rmSync(copy, { recursive: true, force: true });
  execFileSync("ditto", [packed, copy]);
  if (exists()) {
    quit();
    forgetPermission();
    rmSync(installed, { recursive: true });
  }
  renameSync(copy, installed);
}

const open = () => execFileSync("open", [installed]);

function remove() {
  quit();
  forgetPermission();
  spawnSync("defaults", ["delete", id]);
  rmSync(installed, { recursive: true, force: true });
}

module.exports = { id, exists, isCurrent, isOpen, resource, install, open, quit, remove };
