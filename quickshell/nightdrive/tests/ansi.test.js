"use strict";

const { test } = require("node:test");
const assert = require("node:assert/strict");

const { stripAnsi } = require("../logic/ansi.js");

test("stripAnsi: строка с кодами раскраски → чистый текст", () => {
  const colored = "\x1b[1;90m  > \x1b[0m  Xiaomi_83FC     psk     ****    \n";
  assert.equal(stripAnsi(colored), "  >   Xiaomi_83FC     psk     ****    \n");
});

test("stripAnsi: строка без кодов не меняется", () => {
  assert.equal(stripAnsi("Powered: yes\n"), "Powered: yes\n");
});

test("stripAnsi: не-строка → пустая строка (защита биндинга)", () => {
  assert.equal(stripAnsi(undefined), "");
  assert.equal(stripAnsi(null), "");
  assert.equal(stripAnsi(42), "");
});

test("stripAnsi: серия кодов и код с точкой с запятой", () => {
  assert.equal(stripAnsi("\x1b[0m\x1b[90ma\x1b[1;39mb\x1b[m"), "ab");
});
