"use strict";

// Data-only helper for the collapsed island's MPRIS track-title fallback.
// Usable from both QML import and node --test.
function collapsedTrackTitle(isPlaying, title) {
  if (isPlaying !== true || typeof title !== "string") return "";
  return title.trim();
}

if (typeof module !== "undefined") module.exports = { collapsedTrackTitle };
