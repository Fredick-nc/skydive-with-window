#!/usr/bin/env node
const { createInterface } = require("node:readline/promises");
const app = require("../lib/app");
const desktop = require("../lib/desktop");
const { version } = require("../package.json");

const help = `Gives Skydive a macOS desktop of its own, in a window, so that it leaves your mouse alone.

skydive-window             open the window (installs or updates it first, if need be)
skydive-window status      see what is running
skydive-window quit        close it; the agent pauses until you open it again
skydive-window uninstall   remove everything, the agent's account and its files included`;

function open() {
  if (!app.isCurrent()) {
    const isUpdate = app.exists();
    app.install();
    console.log(`Skydive Window ${version} is installed.`);
    if (isUpdate) console.log("macOS takes an update for a new app, so please allow it in Accessibility once more.");
  }
  app.open();
}

function status() {
  console.log(`Skydive Window ${version}`);
  console.log(`Window:  ${app.isOpen() ? "open" : "closed"}`);
  console.log(`Desktop: ${desktopState()}`);
}

function desktopState() {
  if (!desktop.exists()) return "not set up yet";
  if (!desktop.isOn()) return "off";
  return app.isOpen() ? "running" : "paused until the window is open";
}

async function uninstall() {
  if (desktop.exists()) {
    console.log("This closes everything on the agent's desktop and deletes its account with all its files.");
    const terminal = createInterface({ input: process.stdin, output: process.stdout });
    const answer = await terminal.question('Type "yes" to go on: ');
    terminal.close();
    if (answer.trim() !== "yes") return console.log("Nothing was removed.");
    app.quit();
    desktop.remove();
  }
  app.remove();
  console.log("Removed. The shared folder /Users/Shared/Skydive Shared stays, if there is one.");
  console.log("If nothing else needs Screen Sharing, turn it off in System Settings.");
  console.log("Last step: npm uninstall -g skydive-window");
}

const commands = {
  open,
  status,
  quit: app.quit,
  uninstall,
  "--version": () => console.log(version),
  "--help": () => console.log(help),
};

async function main([name = "open"]) {
  if (!Object.hasOwn(commands, name)) {
    console.error(`There is no "${name}".\n\n${help}`);
    process.exitCode = 1;
    return;
  }
  try {
    await commands[name]();
  } catch (error) {
    console.error(`That did not work: ${error.message}`);
    if (error.code === "EACCES") console.error("Only an administrator of this Mac can change the Applications folder.");
    process.exitCode = 1;
  }
}

main(process.argv.slice(2));
