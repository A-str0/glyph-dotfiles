"use strict";

const { test } = require("node:test");
const assert = require("node:assert/strict");

const { STEP_THRESHOLD, createStepper, command, direction } = require("../logic/edgescroll.js");

test("command: левая зона — яркость, +1 → 5%+, −1 → 5%-", () => {
  assert.deepEqual(command("left", 1), ["brightnessctl", "set", "5%+"]);
  assert.deepEqual(command("left", -1), ["brightnessctl", "set", "5%-"]);
});

test("command: правая зона — громкость дефолтного sink", () => {
  assert.deepEqual(command("right", 1), ["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", "5%+"]);
  assert.deepEqual(command("right", -1), ["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", "5%-"]);
});

test("command: неизвестная зона или нулевое направление → null", () => {
  assert.equal(command("top", 1), null);
  assert.equal(command("left", 0), null);
  assert.equal(command("right", 2), null);
});

test("STEP_THRESHOLD: стандартный шаг колеса 120", () => {
  assert.equal(STEP_THRESHOLD, 120);
});

test("stepper: ровный шаг ±120 → ±1", () => {
  const s = createStepper();
  assert.equal(s(120), 1);
  assert.equal(s(-120), -1);
});

test("stepper: крупная дельта за раз даёт несколько шагов", () => {
  const s = createStepper();
  assert.equal(s(240), 2);
  assert.equal(s(-360), -3);
});

test("stepper: мелкие дельты трекпада копятся до порога, остаток хранится", () => {
  const s = createStepper();
  assert.equal(s(60), 0);
  assert.equal(s(59), 0);
  assert.equal(s(1), 1); // 60 + 59 + 1 = 120
  assert.equal(s(-45), 0);
  assert.equal(s(-45), 0);
  assert.equal(s(-45), -1); // −135 → −1, остаток −15
});

test("stepper: остаток симметрично переносится в минус", () => {
  const s = createStepper();
  assert.equal(s(180), 1); // остаток 60
  assert.equal(s(-180), -1); // 60 − 180 = −120 → −1, остаток 0
});

test("stepper: нечисловая дельта игнорируется, аккумулятор не тронут", () => {
  const s = createStepper();
  assert.equal(s(NaN), 0);
  assert.equal(s(undefined), 0);
  assert.equal(s(Infinity), 0);
  assert.equal(s(120), 1); // аккумулятор пуст
});

test("stepper: собственный порог", () => {
  const s = createStepper(50);
  assert.equal(s(80), 1); // остаток 30
  assert.equal(s(20), 1); // 30 + 20 = 50
});

// Q7: направление колеса на шкалах — natural (колесо вверх = больше) —
// Theme.gaugeScrollInverted = false; инверсия — флип одной константы.
test("direction: natural без инверсии, знак флипается при inverted=true", () => {
  assert.equal(direction(1, false), 1);
  assert.equal(direction(-1, false), -1);
  assert.equal(direction(2, false), 1);
  assert.equal(direction(1, true), -1);
  assert.equal(direction(-1, true), 1);
  // Нулевой шаг и мусор — 0 (bump не запускается).
  assert.equal(direction(0, false), 0);
  assert.equal(direction(NaN, true), 0);
  assert.equal(direction(Infinity, true), 0);
  // undefined-флаг трактуется как natural (not true).
  assert.equal(direction(1, undefined), 1);
});
