"use strict";

// Логика OSD-пилюли (Q6 «Тихий HUD»): отображение для одного наджа.
// Чистые функции — тестируются в tests/osd.test.js без Quickshell/Qt.

// Показ по наджу, авто-скрытие после 1.5s покоя; повторные наджи
// перезапускают таймер — очередь не копится. Task 19.1 (D): появление
// поповера — слайд из угла островка + fade 160ms OutCubic (SHOW_MS);
// скрытие — обратный слайд в угол + fade 120ms (FADE_MS).
const HOLD_MS = 1500;
const FADE_MS = 120;
const SHOW_MS = 160;

// clamp01(x): значение бара OSD, [0..1]. Нечисловое/undefined → 0
// (нет данных — пустой бар, а не NaN-биндинг в QML).
function clamp01(x) {
  const n = Number(x);
  if (!Number.isFinite(n)) return 0;
  return Math.min(1, Math.max(0, n));
}

// display(kind, state): { icon, value, accent } | null.
// kind — то, что прилетает в Hud.nudge / IpcHandler "hud".
// state — срез синглтонов в момент показа:
//   { volume, muted, micValue, micMuted, brightness } — все значения 0..1.
// mute (и micMuted) прижимают бар к нулю — иконка несёт состояние мьюта,
// как шкала рамки (FrameGauge fillValue при mute = 0). Неизвестный kind →
// null (OSD не показываем) — опечатка в вызывающем не рисует пустую пилюлю.
function display(kind, state) {
  const s = typeof state === "object" && state !== null ? state : {};
  switch (kind) {
    case "volume":
      return { icon: "volume_up", value: clamp01(s.volume), accent: "neon" };
    case "mute":
      return s.muted
        ? { icon: "volume_off", value: 0, accent: "neon" }
        : { icon: "volume_up", value: clamp01(s.volume), accent: "neon" };
    case "mic":
      return s.micMuted
        ? { icon: "mic_off", value: 0, accent: "neon" }
        : { icon: "mic", value: clamp01(s.micValue), accent: "neon" };
    case "brightness":
      return { icon: "brightness_high", value: clamp01(s.brightness), accent: "plasma" };
    default:
      return null;
  }
}

// P2 (T17 review): контракт «неизвестный kind → null → пилюля не показывается»
// должен быть проверяем на стороне Osd.qml без хрупкой проверки display() на месте.
const KINDS = ["volume", "mute", "mic", "brightness"];
function isKnown(kind) {
  return KINDS.indexOf(kind) !== -1;
}

// Q7 (два локальных поповера вместо центральной пилюли):

// side(kind): поповер, который показывает этот надж — "left" (яркость, под
// левым пробегом шкалы) | "right" (громкость/мьюмик, под правым);
// неизвестный kind → null (QML гасит оба поповера).
function side(kind) {
  if (kind === "brightness") return "left";
  if (kind === "volume" || kind === "mute" || kind === "mic") return "right";
  return null;
}

// hasBar(kind): бар нужен volume/mute/brightness; mic — только иконка+текст
// (пустых пилюль нет — бриф Q7).
function hasBar(kind) {
  return kind !== "mic";
}

// text(kind, state): подпись значения. mic при мьюте — «off»; иначе проценты
// по display(). Неизвестный kind → "" (пустой текст не рисуется).
function text(kind, state) {
  const s = typeof state === "object" && state !== null ? state : {};
  if (kind === "mic" && s.micMuted) return "off";
  const d = display(kind, s);
  return d ? Math.round(d.value * 100) + "%" : "";
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { HOLD_MS, FADE_MS, SHOW_MS, clamp01, display, isKnown, side, hasBar, text };
}
