"use strict";

const { test } = require("node:test");
const assert = require("node:assert/strict");

const { score, filter } = require("../logic/fuzzy.js");

test("score: подпоследовательность 'fir' в 'Firefox' → > 0", () => {
  assert.ok(score("fir", "Firefox") > 0);
});

test("score: 'xyz' не подпоследовательность 'Firefox' → null", () => {
  assert.equal(score("xyz", "Firefox"), null);
});

test("score: непрерывное совпадение 'fir' выше разреженного 'frx'", () => {
  // В «Firefox» нет соседних 'ff' (второй 'f' на позиции 4), поэтому бриф-пример
  // «ff» заменён на честную пару: 'fir' подряд, 'frx' с разрывами.
  assert.ok(score("fir", "Firefox") > score("frx", "Firefox"));
});

test("score: регистр игнорируется в обе стороны", () => {
  assert.ok(score("FIR", "firefox") > 0);
  assert.ok(score("fir", "FIREFOX") > 0);
});

test("score: начало слова даёт бонус", () => {
  assert.ok(score("f", "Firefox") > score("f", "afirefox"));
});

test("score: начало слова в середине текста тоже даёт бонус", () => {
  assert.ok(score("m", "Night Manager") > score("m", "Nightmare"));
});

test("score: запрос длиннее текста → null", () => {
  assert.equal(score("firefoxq", "Firefox"), null);
});

test("score: пустой запрос → null (совпадение решает filter)", () => {
  assert.equal(score("", "Firefox"), null);
});

test("score: не-строки → null", () => {
  assert.equal(score(null, "Firefox"), null);
  assert.equal(score("fir", undefined), null);
});

test("filter: пустой запрос → все элементы в исходном порядке", () => {
  assert.deepEqual(filter("", ["Kitty", "Firefox"], x => x), ["Kitty", "Firefox"]);
});

test("filter: сортировка по score по убыванию", () => {
  // «ma»: в «Night Manager» начало слова (m после пробела + подряд), в «Emacs» — разрыв.
  assert.deepEqual(filter("ma", ["Emacs", "Night Manager"], x => x), ["Night Manager", "Emacs"]);
});

test("filter: несовпавшие исключаются", () => {
  assert.deepEqual(filter("xyz", ["Firefox", "Kitty"], x => x), []);
});

test("filter: keyFn применяется к элементам", () => {
  const items = [{ n: "Vim" }, { n: "Emacs" }];
  assert.deepEqual(filter("v", items, x => x.n), [{ n: "Vim" }]);
});

test("filter: равный score — исходный порядок (стабильность)", () => {
  assert.deepEqual(filter("fi", ["Files", "Fira"], x => x), ["Files", "Fira"]);
});
