"use strict";

const { test } = require("node:test");
const assert = require("node:assert/strict");

const { HOLD_MS, FADE_MS, SHOW_MS, clamp01, display, isKnown, side, hasBar, text } =
    require("../logic/osd.js");

// Спека Q6 (docs/superpowers/specs/2026-12-01-quiet-hud-delta.md): показ по
// наджу, авто-скрытие после 1.5s покоя. Task 19.1 (D): появление поповера —
// слайд из угла островка + fade 160ms OutCubic (SHOW_MS); скрытие — обратный
// слайд в угол + fade 120ms (FADE_MS). Пин против дрейфа.
test("константы OSD соответствуют спеке Q6/Q7 + task 19.1", () => {
  assert.equal(HOLD_MS, 1500);
  assert.equal(FADE_MS, 120);
  assert.equal(SHOW_MS, 160);
});

// Q7: side(kind) — какой из двух поповеров у шкал показывает надж:
// brightness → левый, volume/mute/mic → правый, неизвестный → null.
test("side: brightness слева, volume/mute/mic справа, неизвестный — null", () => {
  assert.equal(side("brightness"), "left");
  assert.equal(side("volume"), "right");
  assert.equal(side("mute"), "right");
  assert.equal(side("mic"), "right");
  assert.equal(side("waveform"), null);
  assert.equal(side(""), null);
});

// Q7: hasBar — mic без бара (иконка+текст), остальные с баром.
test("hasBar: mic без бара, остальные с баром", () => {
  assert.equal(hasBar("mic"), false);
  assert.equal(hasBar("volume"), true);
  assert.equal(hasBar("mute"), true);
  assert.equal(hasBar("brightness"), true);
});

// Q7: text — проценты по display(); мьютнутый mic — «off»; неизвестный — "".
test("text: проценты, mic off, пустая строка на неизвестном", () => {
  assert.equal(text("volume", { volume: 0.7 }), "70%");
  assert.equal(text("brightness", { brightness: 0.25 }), "25%");
  assert.equal(text("mute", { volume: 0.5, muted: true }), "0%"); // mute-надж: display даёт volume_off/value 0 (как в Q6)
  assert.equal(text("mic", { micValue: 0.65, micMuted: false }), "65%");
  assert.equal(text("mic", { micValue: 0.65, micMuted: true }), "off");
  assert.equal(text("mic", {}), "0%"); // muted-флага нет → ветка не-мьюта (ср. display)
  assert.equal(text("waveform", {}), "");
});

// clamp01: бар OSD не может уйти за [0..1]; мусор на входе — 0, не NaN
// (NaN в width-биндинге QML роняет рендер пилюли).
test("clamp01: нормализация и мусор на входе", () => {
  assert.equal(clamp01(0.7), 0.7);
  assert.equal(clamp01(1.5), 1);
  assert.equal(clamp01(-0.2), 0);
  assert.equal(clamp01(0), 0);
  assert.equal(clamp01(undefined), 0);
  assert.equal(clamp01("0.5"), 0.5);
  assert.equal(clamp01(NaN), 0);
});

// display: kind → иконка/значение. Mute-ветки прижимают бар к нулю —
// состояние несёт иконка, как шкала рамки (FrameGauge при mute = 0).
test("display: volume — volume_up с текущей громкостью", () => {
  assert.deepEqual(display("volume", { volume: 0.4 }), {
    icon: "volume_up",
    value: 0.4,
    accent: "neon",
  });
});

test("display: mute при мьюте — volume_off, бар 0 (спека Q6)", () => {
  assert.deepEqual(display("mute", { volume: 0.7, muted: true }), {
    icon: "volume_off",
    value: 0,
    accent: "neon",
  });
});

test("display: mute при снятом мьюте — volume_up с громкостью", () => {
  assert.deepEqual(display("mute", { volume: 0.7, muted: false }), {
    icon: "volume_up",
    value: 0.7,
    accent: "neon",
  });
});

test("display: mic — mic_off при мьюте источника, mic со значением иначе", () => {
  assert.deepEqual(display("mic", { micValue: 0.65, micMuted: true }), {
    icon: "mic_off",
    value: 0,
    accent: "neon",
  });
  assert.deepEqual(display("mic", { micValue: 0.65, micMuted: false }), {
    icon: "mic",
    value: 0.65,
    accent: "neon",
  });
});

test("display: brightness — brightness_high, accent plasma (шкала слева)", () => {
  assert.deepEqual(display("brightness", { brightness: 1 }), {
    icon: "brightness_high",
    value: 1,
    accent: "plasma",
  });
});

test("display: значения нормализуются clamp01 в каждом kind", () => {
  assert.equal(display("volume", { volume: 2 }).value, 1);
  assert.equal(display("mic", { micValue: -3, micMuted: false }).value, 0);
  assert.equal(display("brightness", { brightness: "0.25" }).value, 0.25);
});

// Неизвестный kind → null: опечатка в IpcHandler-вызове не рисует пустую
// пилюлю; Osd.qml по null гасит показ.
test("display: неизвестный kind → null", () => {
  assert.equal(display("waveform", {}), null);
  assert.equal(display("", {}), null);
});

// Обрыв state (нет срезов синглтонов) — без исключений: volume → 0,
// mute без muted-флага трактуется как не-мьют (bar показывает громкость).
test("display: отсутствующий state не кидает", () => {
  assert.deepEqual(display("volume", {}), { icon: "volume_up", value: 0, accent: "neon" });
  assert.deepEqual(display("volume"), { icon: "volume_up", value: 0, accent: "neon" });
  // muted-флага нет → ветка не-мьюта (volume_up), не volume_off.
  assert.deepEqual(display("mute", {}), { icon: "volume_up", value: 0, accent: "neon" });
});
