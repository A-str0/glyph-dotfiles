"use strict";

// ANSI-чистка вывода iwctl/bluetoothctl (services/Net.qml, services/Bt.qml):
// чистая функция без this — работает и в node --test, и в QML import.
// (QML-import: `import "../logic/ansi.js" as Ansi`; node: require.)

// iwctl красит таблицы ANSI-кодами даже в pipe, bluetoothctl — статусные
// строки; парсеры работают только по чистому тексту.
const ANSI_RE = /\x1b\[[0-9;]*m/g;

// stripAnsi(s): текст без CSI-код раскраски; не-строка → "" (защита биндинга).
function stripAnsi(s) {
  if (typeof s !== "string") return "";
  return s.replace(ANSI_RE, "");
}

if (typeof module !== "undefined") module.exports = { stripAnsi };
