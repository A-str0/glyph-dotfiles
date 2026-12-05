"use strict";

// Дуговая параметризация пробегов шкал НА РАМКЕ (delta D1, refinement
// 2026-12-01: «не должно заполнять всю ширину рамки» + L-пробег 3:2).
// Чистые функции — тестируются в tests/framepath.test.js без Quickshell/Qt.
//
// Рамка — лента толщиной frameWidth со скруглением внутреннего контура
// radius (bar/Frame.qml). Средняя линия ленты: прямые с отступом
// frameWidth/2 от кромок экрана + четверть-дуги радиуса
// radius + frameWidth/2 вокруг ТЕХ ЖЕ центров, что и дуги внутреннего
// контура (frameWidth + radius от кромок). Шкала — ТОНКИЙ штрих (≈3px,
// bar/FrameGauge.qml) вдоль этой средней линии: касательно-непрерывно,
// но КОРОЧЕ ленты — ink рамки остается виден с обеих сторон зажжённой
// линии.
//
// Пробег стороны — L вокруг ВЕРХНЕГО угла: верхний сегмент T по средней
// линии верхней ленты + четверть-дуга угла + боковой сегмент S вниз от
// стыка. Длины — от высоты экрана: S = 0.10·h, T = 1.5·S (T:S = 3:2,
// угловая дуга вне отношения; Q7: S укорочен с 0.2·h — стенд зафиксировал
// слайдер на 10%). Заполнение
// стартует с ДАЛЬНЕГО конца верхнего сегмента (точка ближе к центру
// экрана), идет к углу и вниз по боку (кламп value в [0..1]).
//
// Углы — градусы ЭКРАННОЙ системы QML (y вниз): 0° = восток, 90° = юг.

// Точка окружности с центром (cx, cy), радиусом r под углом angleDeg.
function pointOnCircle(cx, cy, r, angleDeg) {
  const a = (angleDeg * Math.PI) / 180;
  return { x: cx + r * Math.cos(a), y: cy + r * Math.sin(a) };
}

// Дуга-сегмент средней линии: a0 → a1 коротким разворотом (|a1−a0| = 90°);
// x/y — естественная конечная точка (для базового штриха на весь пробег);
// cw — направление разворота для QML PathArc: рост угла = по часовой
// (PathArc.Clockwise), убывание = против (PathArc.Counterclockwise).
// Без верного флага Qt рисует зеркальную дугу вокруг чужого центра.
function arcSegment(cx, cy, r, a0, a1) {
  const end = pointOnCircle(cx, cy, r, a1);
  return {
    kind: "arc",
    cx, cy, r, a0, a1,
    cw: a1 > a0,
    x0: pointOnCircle(cx, cy, r, a0).x,
    y0: pointOnCircle(cx, cy, r, a0).y,
    x: end.x,
    y: end.y,
    len: (Math.PI * r) / 2,
  };
}

// Пробег стороны side ("left" | "right"): L-сегменты в порядке заполнения
// (верхний сегмент → угловая дуга → боковой сегмент) с длинами topLen/
// sideLen. Неизвестная сторона → null.
function runGeometry(w, h, frameWidth, radius, side) {
  const fw = frameWidth;
  const rc = radius + fw / 2;
  if (side !== "left" && side !== "right") return null;

  // Длины L-пробега от высоты экрана (спека Q7: S = 0.10·h,
  // T = 1.5·S — дуга вне отношения).
  const S = Math.max(0, 0.10 * h);
  const T = 1.5 * S;
  const cxCorner = side === "left" ? fw + radius : w - fw - radius;
  const cyCorner = fw + radius;
  const cxLine = side === "left" ? fw / 2 : w - fw / 2;

  const topLine = {
    kind: "line",
    x0: side === "left" ? cxCorner + T : cxCorner - T,
    y0: fw / 2,
    x: cxCorner,
    y: fw / 2,
    len: T,
  };
  const cornerArc = side === "left"
    ? arcSegment(cxCorner, cyCorner, rc, 270, 180) // от верхней ленты влево-вниз
    : arcSegment(cxCorner, cyCorner, rc, 270, 360); // зеркально вправо-вниз
  const sideLine = {
    kind: "line",
    x0: cxLine,
    y0: cyCorner,
    x: cxLine,
    y: cyCorner + S,
    len: S,
  };

  const segments = [topLine, cornerArc, sideLine];
  const length = segments.reduce((s, seg) => s + seg.len, 0);
  return {
    side,
    topLen: T,
    sideLen: S,
    start: { x: topLine.x0, y: topLine.y0 },
    end: { x: sideLine.x, y: sideLine.y },
    segments,
    length,
  };
}

// Точка на пробеге на расстоянии dist от старта (кламп в [0..length]).
function pointAtLength(run, dist) {
  let t = Math.min(run.length, Math.max(0, dist));
  const last = run.segments[run.segments.length - 1];
  for (const seg of run.segments) {
    if (t <= seg.len || seg === last) {
      const k = seg.len > 0 ? Math.min(1, Math.max(0, t / seg.len)) : 0;
      if (seg.kind === "line") {
        return { x: seg.x0 + (seg.x - seg.x0) * k, y: seg.y0 + (seg.y - seg.y0) * k };
      }
      return pointOnCircle(seg.cx, seg.cy, seg.r, seg.a0 + (seg.a1 - seg.a0) * k);
    }
    t -= seg.len;
  }
}

// Заполнение [0..value·length] частями для штрихов QML: полные сегменты
// проходят как есть, последний активный усекается. Каждая часть несёт
// конечную точку x/y (у неактивных — вырождена в начальную, чтобы контур
// с RoundCap не оставил точку; QML дополнительно гасит strokeWidth).
function fillParts(run, value) {
  if (!run) return [];
  const v = Math.min(1, Math.max(0, value));
  let target = v * run.length;
  const parts = [];
  for (const seg of run.segments) {
    if (target <= 0) {
      parts.push(inactivePart(seg));
      continue;
    }
    if (target >= seg.len) {
      parts.push(activePart(seg, seg.a1, seg.x, seg.y));
      target -= seg.len;
    } else {
      const k = seg.len > 0 ? target / seg.len : 0;
      if (seg.kind === "line") {
        parts.push(activePart(seg, null, seg.x0 + (seg.x - seg.x0) * k, seg.y0 + (seg.y - seg.y0) * k));
      } else {
        const aT = seg.a0 + (seg.a1 - seg.a0) * k;
        const p = pointOnCircle(seg.cx, seg.cy, seg.r, aT);
        parts.push(activePart(seg, aT, p.x, p.y));
      }
      target = 0;
    }
  }
  return parts;
}

function activePart(seg, a1, x, y) {
  return seg.kind === "arc"
    ? { kind: "arc", active: true, cx: seg.cx, cy: seg.cy, r: seg.r, a0: seg.a0, a1, cw: seg.cw, x0: seg.x0, y0: seg.y0, x, y }
    : { kind: "line", active: true, x0: seg.x0, y0: seg.y0, x, y };
}

function inactivePart(seg) {
  return seg.kind === "arc"
    ? { kind: "arc", active: false, cx: seg.cx, cy: seg.cy, r: seg.r, a0: seg.a0, a1: seg.a0, cw: seg.cw, x0: seg.x0, y0: seg.y0, x: seg.x0, y: seg.y0 }
    : { kind: "line", active: false, x0: seg.x0, y0: seg.y0, x: seg.x0, y: seg.y0 };
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { runGeometry, pointAtLength, fillParts, pointOnCircle };
}
