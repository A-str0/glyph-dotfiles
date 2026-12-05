"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const { parseList } = require("../logic/wall.js");

test("parseList: корректные строки name<TAB>current<TAB>path", () => {
  const rows = parseList("night-drive\t1\t/home/w/night-drive.png\nsunset\t0\t/home/w/sunset.jpg\n");
  assert.deepEqual(rows, [
    { name: "night-drive", path: "/home/w/night-drive.png", current: true },
    { name: "sunset", path: "/home/w/sunset.jpg", current: false },
  ]);
});

test("parseList: пустой вывод → пустой список", () => {
  assert.deepEqual(parseList(""), []);
  assert.deepEqual(parseList("\n\n"), []);
  assert.deepEqual(parseList(undefined), []);
});

test("parseList: битые строки пропускаются", () => {
  const rows = parseList("only-name\t1\n\t\t\nok\t0\t/path/x.webp\n");
  assert.deepEqual(rows, [{ name: "ok", path: "/path/x.webp", current: false }]);
});

test("parseList: current отличает 1 от 0 и мусора", () => {
  const rows = parseList("a\t1\t/p1\nb\t0\t/p2\nc\tyes\t/p3\n");
  assert.equal(rows[0].current, true);
  assert.equal(rows[1].current, false);
  assert.equal(rows[2].current, false);
});
