// The agent's desktop: a macOS account of its own. The app creates it, because macOS asks the person some questions then.
const { execFileSync, spawnSync } = require("node:child_process");
const app = require("./app");

const account = "skydive-window";

const exists = () => spawnSync("id", [account]).status === 0;
const isOn = () => exists() && spawnSync("pgrep", ["-U", account, "-x", "Dock"]).status === 0;

/** Asks for an administrator's password in the terminal. */
function remove() {
  execFileSync("sudo", ["/bin/sh", app.resource("remove-desktop.sh"), account], { stdio: "inherit" });
  spawnSync("security", ["delete-generic-password", "-s", app.id, "-a", account]);
}

module.exports = { exists, isOn, remove };
