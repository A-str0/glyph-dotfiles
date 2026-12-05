"use strict";

// Edge-scroll (delta D3, геометрия T18): wheel-зоны — Г-пробеги шкал вдоль
// верха и боков frame-окна (не 8px-полосы у краёв, как было в D3).
// Левый пробег крутит яркость (brightnessctl), правый — громкость дефолтного
// sink'а (wpctl). Чистые функции — тестируются в tests/edgescroll.test.js.

// Один «щелчок» колеса — стандартный шаг wheel.angleDelta.y.
const STEP_THRESHOLD = 120;

// createStepper(threshold?): аккумулятор дельт колеса — трекпадные события
// несут мелкие angleDelta.y, копим до порога. feed(deltaY) возвращает число
// целых шагов за вызов: +N (вверх), −N (вниз), 0; остаток |acc| < порога
// сохраняется между вызовами. Нечисловые дельты игнорируются целиком.
function createStepper(threshold) {
  const th = typeof threshold === "number" && Number.isFinite(threshold) && threshold > 0
    ? threshold
    : STEP_THRESHOLD;
  let acc = 0;
  return function feed(deltaY) {
    if (typeof deltaY !== "number" || !Number.isFinite(deltaY)) return 0;
    acc += deltaY;
    let steps = 0;
    while (acc >= th) { steps += 1; acc -= th; }
    while (acc <= -th) { steps -= 1; acc += th; }
    return steps;
  };
}

// command(zone, direction): argv для Quickshell Process (см. bar/Frame.qml).
// zone "left" → яркость, "right" → громкость; direction +1 → 5%+, −1 → 5%-.
// Неизвестная зона / направление вне ±1 → null (вызова не будет).
function command(zone, direction) {
  if (zone !== "left" && zone !== "right") return null;
  if (direction !== 1 && direction !== -1) return null;
  const arg = direction > 0 ? "5%+" : "5%-";
  return zone === "left"
    ? ["brightnessctl", "set", arg]
    : ["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", arg];
}

// direction(steps, inverted): знак шага колеса для command(). steps > 0 —
// колесо вверх; inverted (Theme.gaugeScrollInverted, Q7 — инвертировано
// по фидбеку: колесо вниз = увеличение) переворачивает знак. steps = 0 → 0
// (вызова не будет); сторона QML проверяет это до вызова.
function direction(steps, inverted) {
  if (typeof steps !== "number" || !Number.isFinite(steps) || steps === 0) return 0;
  const sign = steps > 0 ? 1 : -1;
  return inverted === true ? -sign : sign;
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { STEP_THRESHOLD, createStepper, command, direction };
}
