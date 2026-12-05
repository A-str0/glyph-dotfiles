"use strict";

// Парсеры вывода iwctl для services/Net.qml: чистые функции без this —
// работают и в node --test, и в QML import.
// (QML-import: `import "../logic/net.js" as NetLogic`; node: require.)

// Вход всегда уже прогнан через ansi.stripAnsi — здесь только табличный разбор.

// Security-токены iwd в таблице get-networks (живая проверка: «psk»);
// новый токен iwd → строка сети пропускается парсером (см. SECURITY_RE).
const SECURITY_RE = /(?:open|psk|sae|wep|8021x)/i;

// parseNetworks(text): список сетей таблицы `iwctl station wlan0 get-networks`.
// Строка данных: [> ] имя  security  ****  — маркер «>» = текущая сеть,
// security — токен SECURITY_RE, сигнал — звёздочки. Заголовки/разделители без
// звёздочек, поэтому в данные не попадают. Возвращает [{ssid, security,
// signal, connected}]; не-строка/мусор → [].
function parseNetworks(text) {
  if (typeof text !== "string") return [];
  const rows = [];
  for (const raw of text.split("\n")) {
    const line = raw.replace(/\t/g, "    ");
    // >  Name...  security  *+  — минимум две «сигнальные» звезды (минимальный
    // сигнал iwd — одна, оставляем *+ от двух звёзд и выше: заголовок без звёзд).
    const m = line.match(/^\s*(>\s*)?(.*?)\s{2,}(\S+)\s{2,}(\*+)\s*$/);
    if (!m) continue;
    if (!SECURITY_RE.test(m[3])) continue;
    const ssid = m[2].trim();
    if (ssid === "") continue;
    rows.push({
      ssid,
      security: m[3].toLowerCase(),
      signal: m[4].length,
      connected: m[1] !== undefined,
    });
  }
  return rows;
}

// parseAdapterPowered(text): свойство Powered из `iwctl adapter phy0 show`
// («*» слева — маркер Settable). true/false; строки нет → null.
function parseAdapterPowered(text) {
  if (typeof text !== "string") return null;
  const m = text.match(/^\s*\*?\s*Powered\s+(\S+)\s*$/m);
  if (!m) return null;
  return m[1] === "on";
}

// parseStationRssi(text): RSSI из `iwctl station wlan0 show` (строка
// «RSSI  -49 dBm», Q2 — палочки сигнала). Целые dBm; строки нет/мусор → null
// (у вызывающего — прежнее значение).
function parseStationRssi(text) {
  if (typeof text !== "string") return null;
  const m = text.match(/^\s*RSSI\s+(-?\d+)\s+dBm\s*$/m);
  return m ? Number(m[1]) : null;
}

// signalBars(rssi): уровень палочек 1..3 (подключены) по эмпирическим
// порогам: ≥ -60 dBm — 3, ≥ -70 — 2, слабее — 1 (подключение есть всегда
// есть минимум одна палочка). Не-число/нет данных → 0 (палочки скрыты).
function signalBars(rssi) {
  if (typeof rssi !== "number" || !Number.isFinite(rssi)) return 0;
  if (rssi === 0 || rssi > 0) return 0; // dBm всегда ≤ 0; 0/положительное — «неизвестно» (Net.qml)
  if (rssi >= -60) return 3;
  if (rssi >= -70) return 2;
  return 1;
}

// signalQuality(rssi): качество сигнала 0..100 — clamp(2·(rssi+100), 0, 100)
// (линейное 2·(dBm+100): ≥ -50 dBm — полное). Не-число/нет данных → null —
// вызывающий показывает «--%» (Q9).
function signalQuality(rssi) {
  if (typeof rssi !== "number" || !Number.isFinite(rssi)) return null;
  if (rssi === 0 || rssi > 0) return null; // dBm всегда ≤ 0; 0/положительное — «неизвестно» (Net.qml)
  return Math.min(100, Math.max(0, 2 * (rssi + 100)));
}

if (typeof module !== "undefined")
  module.exports = { parseNetworks, parseAdapterPowered, parseStationRssi, signalBars, signalQuality };
