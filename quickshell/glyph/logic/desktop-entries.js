"use strict";

function desktopIdKey(id) {
  if (typeof id !== "string") return "";
  return id.trim().split(/[\\/]/).pop().replace(/\.desktop$/i, "");
}

function findDesktopEntry(entries, desktopId) {
  const wanted = desktopIdKey(desktopId);
  if (!wanted || !Array.isArray(entries)) return null;
  return entries.find(entry => entry !== null
    && typeof entry === "object"
    && desktopIdKey(entry.id) === wanted) || null;
}

if (typeof module !== "undefined") module.exports = { findDesktopEntry };
