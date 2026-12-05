"use strict";

// Парсер вывода `wallpaper list` — строки «name<TAB>current<TAB>path».
// Чистые функции без this: работают и в node --test, и в QML import
// (паттерн logic/net.js).

// parseList(text) → [{name, path, current}]. Битые строки (не 3 поля,
// пустые) молча пропускаются — скрипт им их не присылает, но и не падаем.
function parseList(text) {
  const rows = [];
  for (const line of String(text === undefined ? "" : text).split("\n")) {
    if (line === "") continue;
    const f = line.split("\t");
    if (f.length !== 3) continue;
    const name = f[0].trim();
    const path = f[2].trim();
    if (name === "" || path === "") continue;
    rows.push({ name, path, current: f[1].trim() === "1" });
  }
  return rows;
}

if (typeof module !== "undefined") module.exports = { parseList };
