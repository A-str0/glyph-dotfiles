"use strict";

// Fuzzy-поиск лаунчера (launcher/Launcher.qml): чистые функции без this —
// работают и в node --test, и в QML import.
// (QML-import: `import "../logic/fuzzy.js" as FuzzyLogic`; node: `require("./logic/fuzzy.js")`.)

// Баллы подобраны так, чтобы непрерывное совпадение и начало слова стабильно
// выигрывали у разреженной подпоследовательности (см. tests/fuzzy.test.js).
const WORD_BONUS = 10;       // совпадение в начале слова (старт строки или после разделителя)
const CONSECUTIVE_BONUS = 5; // совпадение вплотную к предыдущему (подряд)
const GAP_PENALTY = 5;       // каждый пропущенный символ текста между совпадениями

// Началом слова считаем старт строки и символ после разделителя.
const WORD_SEPARATORS = " -_.";

// score(query, text): null = не совпало, иначе число (больше — лучше).
// Пустой запрос → null: «всё совпадает» решает filter, не score.
function score(query, text) {
  if (typeof query !== "string" || typeof text !== "string") return null;
  if (query === "" || text === "") return null;

  const q = query.toLowerCase();
  const t = text.toLowerCase();

  let total = 0;
  let searchFrom = 0;
  let prevIndex = -2; // -2: первое совпадение не считается «подряд»
  for (let qi = 0; qi < q.length; qi++) {
    const index = t.indexOf(q[qi], searchFrom);
    if (index === -1) return null;

    total += 1;
    if (index === prevIndex + 1) total += CONSECUTIVE_BONUS;
    if (index === 0 || WORD_SEPARATORS.indexOf(t[index - 1]) !== -1) {
      total += WORD_BONUS;
    } else if (index > searchFrom) {
      // Пропущенные символы текста между совпадениями — разреженный запрос.
      total -= GAP_PENALTY * (index - searchFrom);
    }
    searchFrom = index + 1;
    prevIndex = index;
  }
  return total;
}

// filter(query, items, keyFn): совпавшие элементы, отсортированные по score
// по убыванию; равный score сохраняет исходный порядок (сортировка стабильна).
// Пустой запрос → копия items как есть (копия, потому что ListView не замечает
// присвоение того же массива, а мутировать вход нельзя).
function filter(query, items, keyFn) {
  if (!Array.isArray(items)) return [];
  if (query === "") return items.slice();

  const scored = [];
  for (const item of items) {
    const s = score(query, keyFn(item));
    if (s !== null) scored.push({ item, s });
  }
  return scored
    .sort((a, b) => b.s - a.s)
    .map(e => e.item);
}

if (typeof module !== "undefined") module.exports = { score, filter };
