#!/usr/bin/env node
// Opens Skydive Window. Puts it into the Applications folder first, if it is not there yet or not this version.
const { execFileSync, spawnSync } = require("node:child_process");
const { existsSync, readFileSync, renameSync, rmSync } = require("node:fs");
const { join } = require("node:path");
const { version } = require("./package.json");

const packed = join(__dirname, "Skydive Window.app");
// The agent's account can only open it there.
const installed = "/Applications/Skydive Window.app";

/** The program carries the signature of the whole app, so it differs whenever anything does. */
const program = (app) => join(app, "Contents/MacOS/SkydiveWindow");
const isInstalled = () =>
  existsSync(program(installed)) && readFileSync(program(installed)).equals(readFileSync(program(packed)));

/** The agent's programs pause until the app is back. Asking it with AppleScript would need a permission. */
function quit() {
  const mine = ["-U", String(process.getuid()), "-x", "SkydiveWindow"];
  spawnSync("pkill", mine);
  while (spawnSync("pgrep", mine).status === 0) spawnSync("sleep", ["0.1"]);
}

function install() {
  const isUpdate = existsSync(installed);
  // Complete before it takes the old one's place: the program on the agent's desktop starts it at once.
  const copy = `${installed}.new`;
  rmSync(copy, { recursive: true, force: true });
  execFileSync("ditto", [packed, copy]);
  if (isUpdate) quit();
  rmSync(installed, { recursive: true, force: true });
  renameSync(copy, installed);
  console.log(`Skydive Window ${version} is in your Applications folder.`);
  if (isUpdate) {
    console.log("macOS takes an update for a new app: in System Settings, remove Skydive Window from the");
    console.log("Accessibility list, then allow it again.");
  }
}

if (process.argv.includes("--version")) {
  console.log(version);
} else {
  try {
    if (!isInstalled()) install();
    execFileSync("open", [installed]);
  } catch (error) {
    console.error(`Skydive Window could not be installed or opened: ${error.message}`);
    if (error.code === "EACCES") console.error("Only an administrator of this Mac can put it into the Applications folder.");
    process.exitCode = 1;
  }
}
