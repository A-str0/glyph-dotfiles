"use strict";

// Парсеры вывода bluetoothctl для services/Bt.qml: чистые функции без this —
// работают и в node --test, и в QML import.
// (QML-import: `import "../logic/bt.js" as BtLogic`; node: require.)

// Вход всегда уже прогнан через ansi.stripAnsi — здесь только строковый разбор.

// parsePowered(text): «Powered: yes|no» из `bluetoothctl show`. true/false;
// строки нет (нет контроллера/демона) → null.
function parsePowered(text) {
  if (typeof text !== "string") return null;
  const m = text.match(/^\s*Powered:\s+(yes|no)\s*$/m);
  if (!m) return null;
  return m[1] === "yes";
}

// parseDevices(text): список из `bluetoothctl devices[ Connected]` —
// строки «Device AA:BB:..:FF Имя (может содержать пробелы)». Возвращает
// [{mac, name}]; пусто/мусор → [].
function parseDevices(text) {
  if (typeof text !== "string") return [];
  const devices = [];
  for (const line of text.split("\n")) {
    const m = line.match(
      /^\s*Device\s+([0-9A-Fa-f]{2}(?::[0-9A-Fa-f]{2}){5})\s*(.*)$/,
    );
    if (!m) continue;
    devices.push({ mac: m[1].toUpperCase(), name: m[2].trim() });
  }
  return devices;
}

if (typeof module !== "undefined") module.exports = { parsePowered, parseDevices };
