// Reconcile per-screen launcher state when outputs are added or removed.

// Use stable name order when compositor focus data is missing or stale.
function selectLauncherScreen(screenNames, focusedOutputName) {
    const liveNames = (Array.isArray(screenNames) ? screenNames : [])
        .filter(name => typeof name === "string" && name.length > 0);
    if (typeof focusedOutputName === "string" && liveNames.indexOf(focusedOutputName) !== -1)
        return focusedOutputName;
    return liveNames.sort()[0] || "";
}

function reconcileScreens(screenNames, selectedScreenName, islandGeometryByScreen,
    batteryHitGeometryByScreen) {
    const isLive = name => screenNames.indexOf(name) !== -1;
    const pruneGeometry = geometries => {
        const pruned = {};
        Object.keys(geometries || {}).forEach(name => {
            if (isLive(name)) pruned[name] = geometries[name];
        });
        return pruned;
    };

    const nextSelectedScreenName = selectedScreenName === "" || isLive(selectedScreenName)
        ? selectedScreenName
        : selectLauncherScreen(screenNames, "");

    return {
        launcherScreenName: nextSelectedScreenName,
        islandGeometryByScreen: pruneGeometry(islandGeometryByScreen),
        batteryHitGeometryByScreen: pruneGeometry(batteryHitGeometryByScreen),
    };
}

if (typeof module !== "undefined") module.exports = { selectLauncherScreen, reconcileScreens };
