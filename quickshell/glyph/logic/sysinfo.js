"use strict";

// Парсинг /proc для singleton'а SysInfo (services/SysInfo.qml).
// Чистые функции от текста — тестируются в tests/sysinfo.test.js
// без Quickshell/Qt (qs в тестовом окружении недоступен).

// Первая строка /proc/stat: "cpu  user nice system idle iowait irq softirq
// steal guest guest_nice" — порядок полей фиксирован ядром (proc(5)).
// Возвращает { idle, total } или null, если строка не разобралась.
function parseCpuLine(statText) {
  if (typeof statText !== "string") return null;
  const first = statText.split("\n", 1)[0];
  if (!first.startsWith("cpu")) return null;
  const fields = first
    .trim()
    .split(/\s+/)
    .slice(1)
    .map(Number);
  if (fields.length < 4 || fields.some(Number.isNaN)) return null;
  // idle и iowait — оба «незанятые» с точки зрения загрузки.
  const idle = fields[3] + (fields[4] || 0);
  const total = fields.reduce((sum, f) => sum + f, 0);
  return { idle, total };
}

// % занятости CPU между двумя сэмплами первой строки /proc/stat.
// Всегда в [0..100]; 0 на битых/пустых данных и при отсутствии прогресса
// (dTotal = 0) — панель не должна видеть NaN.
function cpuPercent(prevStat, curStat) {
  const prev = parseCpuLine(prevStat);
  const cur = parseCpuLine(curStat);
  if (!prev || !cur) return 0;
  const dTotal = cur.total - prev.total;
  const dIdle = cur.idle - prev.idle;
  if (dTotal <= 0) return 0;
  const busy = Math.min(Math.max(dTotal - dIdle, 0), dTotal);
  return (busy / dTotal) * 100;
}

function parseKb(meminfoText, key) {
  const m = meminfoText.match(new RegExp("^" + key + ":\\s+(\\d+) kB$", "m"));
  return m ? Number(m[1]) : null;
}

// % занятости RAM по /proc/meminfo: (MemTotal - MemAvailable) / MemTotal.
// Всегда в [0..100]; 0, если любого поля нет или MemTotal = 0.
function memPercent(meminfoText) {
  if (typeof meminfoText !== "string") return 0;
  const total = parseKb(meminfoText, "MemTotal");
  const avail = parseKb(meminfoText, "MemAvailable");
  if (total === null || avail === null || total <= 0) return 0;
  const used = Math.min(Math.max(total - avail, 0), total);
  return (used / total) * 100;
}

// Экспорт для node-тестов (tests/sysinfo.test.js); в QML-движке модуля нет —
// функции доступны напрямую через импорт файла.
if (typeof module !== "undefined" && module.exports) {
    module.exports = { cpuPercent, memPercent };
}
