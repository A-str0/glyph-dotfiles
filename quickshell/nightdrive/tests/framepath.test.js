"use strict";

const { test } = require("node:test");
const assert = require("node:assert/strict");

const { runGeometry, pointAtLength, fillParts, pointOnCircle } = require("../logic/framepath.js");

// eDP-1 как в живом шелле; константы рамки — theme/Theme.qml.
const W = 1920;
const H = 1200;
const FW = 7;
const R = 12;
const RC = R + FW / 2; // радиус дуги средней линии ленты (15.5)
const ARC = (Math.PI * RC) / 2; // четверть-дуга средней линии
const S = 0.10 * H; // боковой сегмент L-пробега (спека Q7: стенд зафиксировал 10%)
const T = 1.5 * S; // верхний сегмент: T:S = 3:2 (дуга вне отношения)
const TOTAL = T + ARC + S;

const close = (a, b) => Math.abs(a - b) < 1e-9;
const closePoint = (p, x, y) => close(p.x, x) && close(p.y, y);
const closeXY = (p, x, y) => close(p.x, x) && close(p.y, y);

test("runGeometry left: L-пробег = верхний сегмент T + угловая дуга + боковой S", () => {
  const run = runGeometry(W, H, FW, R, "left");
  assert.equal(run.side, "left");
  // Старт — ДАЛЬНИЙ конец верхнего сегмента (точка ближе к центру экрана):
  // заполнение идёт от него К углу и вниз по боку (спека refinement).
  assert.ok(closePoint(run.start, FW + R + T, FW / 2));
  // Конец — конец бокового сегмента: S вниз от стыка дуги с боком.
  assert.ok(closePoint(run.end, FW / 2, FW + R + S));
  assert.equal(run.segments.length, 3);
  const [top, arc, side] = run.segments;
  assert.equal(top.kind, "line");
  assert.equal(arc.kind, "arc");
  assert.equal(side.kind, "line");
  // Верхний сегмент — по средней линии верхней ленты (y = fw/2),
  // от x = fw+R+T К углу (направление −x), длина T.
  assert.ok(close(top.y0, FW / 2) && close(top.y, FW / 2));
  assert.ok(close(top.x0, FW + R + T) && close(top.x, FW + R));
  assert.ok(close(top.len, T));
  // Угловая дуга — вокруг центра скругления внутреннего контура (fw+R от кромок),
  // радиус средней линии ленты.
  assert.ok(closePoint({ x: arc.cx, y: arc.cy }, FW + R, FW + R));
  assert.ok(close(arc.r, RC));
  assert.ok(close(arc.len, ARC));
  // Боковой сегмент — отступ fw/2 от кромки, от конца дуги вниз на S.
  assert.ok(close(side.x0, FW / 2) && close(side.x, FW / 2));
  assert.ok(close(side.y0, FW + R) && close(side.y, FW + R + S));
  assert.ok(close(side.len, S));
  // Сумма сегментов = полная длина пробега.
  assert.ok(close(run.length, TOTAL));
});

test("runGeometry: отношение T:S = 3:2 (дуга вне отношения)", () => {
  for (const h of [800, 1200, 1440]) {
    const run = runGeometry(1920, h, FW, R, "left");
    assert.ok(close(run.topLen / run.sideLen, 1.5), "ratio at h=" + h);
  }
});

test("runGeometry: S = 0.10·h, T = 1.5·S — формула от высоты, без 1200-хардкода", () => {
  for (const h of [800, 1200, 1440]) {
    const run = runGeometry(1920, h, FW, R, "left");
    assert.ok(close(run.sideLen, 0.10 * h), "sideLen at h=" + h);
    assert.ok(close(run.topLen, 1.5 * 0.10 * h), "topLen at h=" + h);
    // Геометрия реально следует за h: конец бокового сегмента и старт
    // верхнего сдвигаются (не захардкожены под конкретный экран).
    assert.ok(close(run.segments[2].y, FW + R + 0.10 * h), "side end at h=" + h);
    assert.ok(close(run.start.x, FW + R + 1.5 * 0.10 * h), "top start at h=" + h);
  }
});

test("runGeometry right: зеркален левому по вертикальной оси", () => {
  const run = runGeometry(W, H, FW, R, "right");
  assert.ok(closePoint(run.start, W - FW - R - T, FW / 2));
  assert.ok(closePoint(run.end, W - FW / 2, FW + R + S));
  const [top, arc, side] = run.segments;
  assert.ok(close(top.x0, W - FW - R - T) && close(top.x, W - FW - R));
  assert.ok(closePoint({ x: arc.cx, y: arc.cy }, W - FW - R, FW + R));
  assert.ok(close(side.x0, W - FW / 2) && close(side.x, W - FW / 2));
  assert.ok(close(run.length, TOTAL));
});

test("runGeometry: неизвестная сторона → null (не молча дать координаты)", () => {
  assert.equal(runGeometry(W, H, FW, R, "top"), null);
  assert.equal(runGeometry(W, H, FW, R, undefined), null);
});

test("pointAtLength: концы и кламп вне [0..length]", () => {
  const run = runGeometry(W, H, FW, R, "left");
  assert.ok(closePoint(pointAtLength(run, 0), run.start.x, run.start.y));
  assert.ok(closePoint(pointAtLength(run, run.length), run.end.x, run.end.y));
  assert.ok(closePoint(pointAtLength(run, -5), run.start.x, run.start.y));
  assert.ok(closePoint(pointAtLength(run, run.length + 5), run.end.x, run.end.y));
});

test("pointAtLength: середина верхнего сегмента — на средней линии верхней ленты", () => {
  const run = runGeometry(W, H, FW, R, "left");
  assert.ok(closePoint(pointAtLength(run, T / 2), FW + R + T / 2, FW / 2));
});

test("pointAtLength: середина угловой дуги — на биссектрисе угла (225° от центра)", () => {
  const run = runGeometry(W, H, FW, R, "left");
  const p = pointAtLength(run, T + ARC / 2);
  const d = RC * Math.SQRT1_2;
  assert.ok(closePoint(p, FW + R - d, FW + R - d));
});

test("pointAtLength: переходы через границы сегментов (верх→дуга→бок)", () => {
  const run = runGeometry(W, H, FW, R, "left");
  // Ровно на границе верх/дуга: конец верхнего сегмента = стык с лентой.
  assert.ok(closePoint(pointAtLength(run, T), FW + R, FW / 2));
  // Чуть дальше — уже на дуге (точная точка: интерполяция угла 270°→180°).
  const q = pointAtLength(run, T + 1);
  const expected = pointOnCircle(FW + R, FW + R, RC, 270 + (180 - 270) * (1 / ARC));
  assert.ok(closePoint(q, expected.x, expected.y));
  // Граница дуга/бок.
  assert.ok(closePoint(pointAtLength(run, T + ARC), FW / 2, FW + R));
  // Чуть дальше — уже на боковой прямой.
  assert.ok(closePoint(pointAtLength(run, T + ARC + 10), FW / 2, FW + R + 10));
});

test("fillParts: value 0 → все части неактивны (заполнения нет); null-run → []", () => {
  const run = runGeometry(W, H, FW, R, "left");
  const empty = fillParts(run, 0);
  assert.equal(empty.length, 3);
  assert.ok(empty.every(p => !p.active));
  assert.deepEqual(fillParts(run, -0.5), empty);
  assert.deepEqual(fillParts(null, 0.5), []);
});

test("fillParts: value 1 → все 3 части полные, конец = конец бокового сегмента", () => {
  const run = runGeometry(W, H, FW, R, "left");
  const parts = fillParts(run, 1);
  assert.equal(parts.length, 3);
  assert.ok(parts.every(p => p.active));
  // Конец верхнего сегмента = стык с лентой; конец дуги = стык с боком;
  // конец бокового = конец пробега.
  assert.ok(closeXY(parts[0], FW + R, FW / 2));
  assert.ok(closeXY(parts[1], FW / 2, FW + R));
  assert.ok(closeXY(parts[2], run.end.x, run.end.y));
  assert.ok(closeXY(parts[2], FW / 2, FW + R + S));
});

test("fillParts: малый v — усечение ВНУТРИ верхнего сегмента, угол ещё тёмен", () => {
  const run = runGeometry(W, H, FW, R, "left");
  const target = T / 3;
  const parts = fillParts(run, target / TOTAL);
  assert.equal(parts[0].active, true);
  assert.equal(parts[0].kind, "line");
  // Усечение между стартом и углом: старт дальний (fw+R+T), движение −x.
  assert.ok(closeXY({ x: parts[0].x0, y: parts[0].y0 }, FW + R + T, FW / 2));
  assert.ok(closeXY(parts[0], FW + R + (2 / 3) * T, FW / 2));
  assert.equal(parts[1].active, false);
  assert.equal(parts[2].active, false);
  // Неактивные вырождены в свою начальную точку (безопасный нулевой контур).
  assert.ok(closeXY(parts[1], parts[1].x0, parts[1].y0));
  assert.ok(closeXY(parts[2], parts[2].x0, parts[2].y0));
});

test("fillParts: усечение внутри угловой дуги", () => {
  const run = runGeometry(W, H, FW, R, "left");
  const parts = fillParts(run, (T + ARC / 2) / TOTAL);
  assert.equal(parts[0].active, true);
  assert.ok(closeXY(parts[0], FW + R, FW / 2)); // верхний сегмент полный
  assert.equal(parts[1].active, true);
  assert.equal(parts[1].kind, "arc");
  // Усечённый конец на биссектрисе (225°); интерполяция к углу экрана.
  const d = RC * Math.SQRT1_2;
  assert.ok(closeXY(parts[1], FW + R - d, FW + R - d));
  assert.ok(close(parts[1].a0, 270) && close(parts[1].a1, 225));
  assert.equal(parts[2].active, false);
});

test("fillParts: усечение внутри бокового сегмента", () => {
  const run = runGeometry(W, H, FW, R, "left");
  const parts = fillParts(run, (T + ARC + S / 2) / TOTAL);
  assert.equal(parts[0].active, true);
  assert.ok(closeXY(parts[0], FW + R, FW / 2));
  assert.equal(parts[1].active, true);
  assert.ok(closeXY(parts[1], FW / 2, FW + R));
  assert.equal(parts[2].active, true);
  assert.equal(parts[2].kind, "line");
  assert.ok(closeXY({ x: parts[2].x0, y: parts[2].y0 }, FW / 2, FW + R));
  assert.ok(closeXY(parts[2], FW / 2, FW + R + S / 2));
});

test("fillParts: кламп значения вне [0..1]", () => {
  const run = runGeometry(W, H, FW, R, "left");
  const over = fillParts(run, 1.5);
  const full = fillParts(run, 1);
  assert.equal(over.length, full.length);
  assert.ok(closeXY(over[2], full[2].x, full[2].y));
});

test("fillParts: конец последней активной части = pointAtLength(value·length)", () => {
  const run = runGeometry(W, H, FW, R, "left");
  // Значения из всех трёх режимов: внутри верха, на дуге, внутри бокового.
  for (const v of [0.08, 0.3, 0.576, 0.58, 0.61, 0.62, 0.87, 1]) {
    const parts = fillParts(run, v).filter(p => p.active);
    const last = parts[parts.length - 1];
    const expected = pointAtLength(run, v * run.length);
    assert.ok(closeXY(last, expected.x, expected.y), "value " + v);
  }
});

test("симметрия: при равном value правое заполнение зеркально левому", () => {
  const left = runGeometry(W, H, FW, R, "left");
  const right = runGeometry(W, H, FW, R, "right");
  for (const v of [0.3, 0.6, 1]) {
    const pl = fillParts(left, v);
    const pr = fillParts(right, v);
    assert.equal(pl.length, pr.length);
    const lastL = pl[pl.length - 1];
    const lastR = pr[pr.length - 1];
    assert.ok(close(lastL.x, W - lastR.x), "mirror x at " + v);
    assert.ok(close(lastL.y, lastR.y), "mirror y at " + v);
  }
});

test("угловая дуга: левый разворот 270°→180° к TL-углу, правый 270°→360° к TR", () => {
  const left = runGeometry(W, H, FW, R, "left");
  const arcL = left.segments[1];
  assert.ok(close(arcL.a0, 270) && close(arcL.a1, 180));
  const right = runGeometry(W, H, FW, R, "right");
  const arcR = right.segments[1];
  assert.ok(close(arcR.a0, 270) && close(arcR.a1, 360));
  // Середина дуги правого пробега — к верхнему ПРАВОМУ углу (315°).
  const d = RC * Math.SQRT1_2;
  const p = pointAtLength(right, T + ARC / 2);
  assert.ok(closePoint(p, W - FW - R + d, FW + R - d));
});

test("cw: флаг направления разворота для QML PathArc (рост угла = Clockwise)", () => {
  // Левый пробег идёт по экрану против часовой стрелки (угол убывает):
  // Qt с Clockwise рисует зеркальную дугу вокруг чужого центра (поймано
  // на живом скриншоте в прошлом раунде — регрессионный тест остаётся).
  const left = runGeometry(W, H, FW, R, "left");
  assert.equal(left.segments[1].cw, false);
  const right = runGeometry(W, H, FW, R, "right");
  assert.equal(right.segments[1].cw, true);
  // Флаг есть и на частях заполнения (активных и вырожденных).
  const parts = fillParts(left, 0.5);
  assert.equal(parts[1].cw, false);
  const partsR = fillParts(right, 0.5);
  assert.equal(partsR[1].cw, true);
});
