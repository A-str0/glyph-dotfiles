// Reconcile per-screen launcher state when outputs are added or removed.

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
        : (screenNames[0] || "");

    return {
        launcherScreenName: nextSelectedScreenName,
        islandGeometryByScreen: pruneGeometry(islandGeometryByScreen),
        batteryHitGeometryByScreen: pruneGeometry(batteryHitGeometryByScreen),
    };
}

if (typeof module !== "undefined") module.exports = { reconcileScreens };
