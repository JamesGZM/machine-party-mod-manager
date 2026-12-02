import { inventoryKey } from "./catalog.js";
import { versionState } from "./versions.js";

export function uninstallEntry(id, disk, bundled) {
  if (!["installed", "legacyInstalled", "needsRepair"].includes(disk)) return undefined;
  return bundled.find(item => item.id === id && item.adapter);
}

export function modAction({managed, verified, game, scan, disk, update, compatible = true}) {
  if (!compatible) {
    if (game && scan === "checking") return "checking";
    if (game && scan === "failed") return "retryCheck";
    if (disk === "installed" || disk === "legacyInstalled") return managed && verified ? "uninstall" : "review";
    if (["restoreResidue", "needsRepair", "gameUpdatedOrModified", "loaderConflict"].includes(disk)) return "review";
    return "appUpdateRequired";
  }
  if (!managed || !verified) return "review";
  if (!game) return "install";
  if (scan === "checking") return "checking";
  if (scan === "failed") return "retryCheck";
  if (disk === "installed" && update) return "updateMod";
  if (disk === "installed" || disk === "legacyInstalled") return "uninstall";
  if (disk === "manualInstall") return "adoptManual";
  if (disk === "identifyPending") return "identify";
  if (disk === "modConflict") return "switch";
  if (disk === "vanilla") return "install";
  return "review";
}

export function catalogAction({page = "catalog", disk, scan, game, installed, approved, bundled, local, version, compatible = true}) {
  const removal = Boolean(game && installed);
  return modAction({
    managed:removal || approved || bundled, verified:removal || approved,
    disk, scan, game,
    update:page === "catalog" && approved && compatible && versionState(local, version, true) === "available",
    compatible
  });
}

export function installationProblem(result, mod) {
  const disk = result.modStates[mod.id];
  if (disk === "installed" && result.installed[inventoryKey(mod)] === mod.version) return null;
  if (disk === "needsRepair" || disk === "gameUpdatedOrModified") return disk;
  return "statusUnavailable";
}
