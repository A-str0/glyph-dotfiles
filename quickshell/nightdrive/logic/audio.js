"use strict";

// Разбор вывода wpctl для singleton'а Audio (services/Audio.qml).
// Чистые функции от текста — тестируются в tests/audio.test.js
// без Quickshell/Qt (qs в тестовом окружении недоступен).

// `wpctl get-volume @DEFAULT_AUDIO_SINK@` отвечает одной строкой:
//   "Volume: 0.70"            — обычный синк
//   "Volume: 0.70 [MUTED]"    — замьюченный (громкость при этом не обнуляется)
// Возвращает { ok, value, muted }: ok=false на пустом/чужом выводе —
// вызывающий оставляет прежнее значение вместо нуля.
function parseWpctlVolume(raw) {
  if (typeof raw !== "string") return { ok: false, value: 0, muted: false };
  const line = raw.trim();
  const marker = "Volume:";
  if (!line.startsWith(marker)) return { ok: false, value: 0, muted: false };

  const muted = /\[MUTED\]/.test(line);
  const numText = line
    .slice(marker.length)
    .replace("[MUTED]", "")
    .trim();
  // Number("") === 0 — пустое числовое поле трактуем как битый вывод,
  // а не как нулевую громкость.
  if (numText === "") return { ok: false, value: 0, muted };
  const value = Number(numText);
  if (!Number.isFinite(value) || value < 0) {
    return { ok: false, value: 0, muted };
  }

  // wpctl допускает overdrive >1.0 — шкала физически ограничена единицей.
  return { ok: true, value: Math.min(1, value), muted };
}

// Экспорт для node-тестов (tests/audio.test.js); в QML-движке модуля нет —
// функции доступны напрямую через импорт файла.
if (typeof module !== "undefined" && module.exports) {
  module.exports = { parseWpctlVolume };
}
