// Чистые функции геометрии niri без this — работают и в node --test, и в QML import.
// (QML-import: `import "../logic/niri.js" as NiriLogic`; node: `require("./logic/niri.js")`.)

// Покрывает ли окно весь логический выход (maximize-to-edges/fullscreen).
function coversOutput(win, logical) {
  if (!win || !logical) return false;
  if (!win.is_focused) return false;
  if (!Array.isArray(win.window_size) || win.window_size.length < 2) return false;
  return win.window_size[0] >= logical.width && win.window_size[1] >= logical.height;
}

// Return only an unambiguous compositor-focused workspace output.
function focusedOutputName(workspaces) {
  if (!Array.isArray(workspaces)) return "";
  let focusedWorkspace = null;
  for (let i = 0; i < workspaces.length; i++) {
    const workspace = workspaces[i];
    if (!workspace || workspace.is_focused !== true) continue;
    if (focusedWorkspace !== null) return "";
    focusedWorkspace = workspace;
  }
  return focusedWorkspace && typeof focusedWorkspace.output === "string"
    ? focusedWorkspace.output
    : "";
}

// QML-движок не имеет module/require — guard делает модуль безопасным для обоих миров.
if (typeof module !== "undefined") module.exports = { coversOutput, focusedOutputName };
