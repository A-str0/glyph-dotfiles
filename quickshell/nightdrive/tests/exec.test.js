"use strict";

const { test } = require("node:test");
const assert = require("node:assert/strict");

const { parseExec } = require("../logic/exec.js");

test("parseExec: field code %u убирается", () => {
  assert.deepEqual(parseExec("foo --bar %u"), ["foo", "--bar"]);
});

test("parseExec: кавычки склеивают пробелы, %F убирается", () => {
  assert.deepEqual(parseExec('"my app" --x %F'), ["my app", "--x"]);
});

test("parseExec: пустая строка → []", () => {
  assert.deepEqual(parseExec(""), []);
});

test("parseExec: не-строка → []", () => {
  assert.deepEqual(parseExec(null), []);
});

test("parseExec: все перечисленные field codes убираются", () => {
  assert.deepEqual(
    parseExec("a %f %F %u %U %d %D %n %N %i %c %k %v %m b"),
    ["a", "b"],
  );
});

test("parseExec: код внутри токена вырезается", () => {
  assert.deepEqual(parseExec("myapp --file=%f"), ["myapp", "--file="]);
});

test("parseExec: одиночный %f → пустой список", () => {
  assert.deepEqual(parseExec("%f"), []);
});

test("parseExec: неизвестный код %s сохраняется", () => {
  assert.deepEqual(parseExec("a %s"), ["a", "%s"]);
});

test("parseExec: табы и лишние пробелы схлопываются", () => {
  assert.deepEqual(parseExec("  a \t b  "), ["a", "b"]);
});
