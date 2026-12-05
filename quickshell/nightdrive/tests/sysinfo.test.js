"use strict";

const { test } = require("node:test");
const assert = require("node:assert/strict");

const { cpuPercent, memPercent } = require("../logic/sysinfo.js");

// Фикстуры первой строки /proc/stat. Порядок полей фиксирован ядром (proc(5)):
// cpu  user nice system idle iowait irq softirq steal guest guest_nice.

test("cpuPercent: idle +300, total +400 → 25", () => {
  // prev: total 300, idle 200. cur: total 700, idle 500.
  const prev = "cpu  50 0 50 200 0 0 0 0 0 0\ncpu0 25 0 25 100 0 0 0 0 0 0\nintr 0\n";
  const cur = "cpu  120 0 80 500 0 0 0 0 0 0\ncpu0 60 0 40 250 0 0 0 0 0 0\nintr 0\n";
  assert.equal(cpuPercent(prev, cur), 25);
});

test("cpuPercent: iowait считается незанятым временем", () => {
  // prev: total 400, idle 100+100. cur: total 750, idle 300+150.
  // dTotal 350, dIdle 250 → busy 100 → 28.5714…%
  const prev = "cpu  100 0 100 100 100 0 0 0 0 0";
  const cur = "cpu  150 0 150 300 150 0 0 0 0 0";
  assert.ok(Math.abs(cpuPercent(prev, cur) - (100 / 350) * 100) < 1e-9);
});

test("cpuPercent: битые/пустые данные → 0 (без NaN)", () => {
  assert.equal(cpuPercent("", ""), 0);
  assert.equal(cpuPercent(null, "cpu  1 2 3 4"), 0);
  assert.equal(cpuPercent("cpu  1 2 3", "cpu  2 4 6"), 0); // < 4 полей
  assert.equal(cpuPercent("processor 1 2 3 4", "cpu  2 4 6 8"), 0); // не cpu-строка
  // Нет прогресса между сэмплами (dTotal = 0) — не делит на ноль.
  const same = "cpu  50 0 50 200 0 0 0 0 0 0";
  assert.equal(cpuPercent(same, same), 0);
});

test("memPercent: MemTotal 16000000, MemAvailable 8000000 → 50", () => {
  const meminfo = [
    "MemTotal:        16000000 kB",
    "MemFree:          8000000 kB",
    "MemAvailable:     8000000 kB",
    "Buffers:           100000 kB",
    "Cached:            500000 kB",
    "SwapTotal:              0 kB",
    "",
  ].join("\n");
  assert.equal(memPercent(meminfo), 50);
});

test("memPercent: отсутствие полей/битые данные → 0 (без NaN)", () => {
  assert.equal(memPercent(""), 0);
  assert.equal(memPercent(null), 0);
  assert.equal(memPercent("MemTotal: 16000000 kB\n"), 0); // нет MemAvailable
  assert.equal(memPercent("MemAvailable: 8000000 kB\n"), 0); // нет MemTotal
});
