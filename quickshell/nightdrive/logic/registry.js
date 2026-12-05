"use strict";

// Реестр глаголов лаунчера-командной строки (план 2026-12-01-launcher-cmdline,
// Task 1): данные + парс ввода, чистые функции без this — работают и в
// node --test, и в QML import (паттерн logic/wall.js).
// (QML-import: `import "../logic/registry.js" as Registry`; node: require.)
//
// Самодостаточен: QML импортирует .js целиком (require между logic-файлами
// сломал бы QML-import), поэтому нечёткий кандидат-тест глагола — локальная
// подпоследовательность; рейтинговый fuzzy (logic/fuzzy.js) остаётся на слое
// строк (Task 2). Глаголы v1 по решению юзера: только глаголы + приложения,
// старые ~30 действий v3 не переносятся.
//
// run: null — заглушка. Реальную функцию подставляет QML-слой (RegistryHost,
// Task 3, контракт run(argsText, ctx)); в logic — чистые данные, никаких
// реализаций здесь.

// Порядок = порядок показа в списках (MRU-сортировка Task 2 сверху меняет).
const REGISTRY = [
  { verb: "vol", name: "Громкость", icon: "volume_up", hint: "установить громкость", args: true, keywords: ["громкость", "звук"], run: null },
  { verb: "bright", name: "Яркость", icon: "brightness_high", hint: "установить яркость", args: true, keywords: ["яркость"], run: null },
  { verb: "wp", name: "Обои", icon: "wallpaper", hint: "сменить обои", args: true, keywords: ["обои", "wallpaper"], run: null },
  { verb: "wifi", name: "Wi-Fi", icon: "wifi", hint: "подключиться к сети", args: true, keywords: ["сеть", "wifi", "вайфай"], run: null },
  { verb: "bt", name: "Bluetooth", icon: "bluetooth", hint: "управление bluetooth", args: true, keywords: ["блютус"], run: null },
  { verb: "shot", name: "Скриншот", icon: "screenshot", hint: "сделать скриншот", args: true, keywords: ["скриншот", "снимок"], run: null },
  { verb: "lock", name: "Заблокировать", icon: "lock", hint: "заблокировать экран", args: false, keywords: ["блокировка"], run: null },
  { verb: "exit", name: "Выход", icon: "logout", hint: "завершить сессию", args: false, keywords: ["выйти"], run: null },
  { verb: "notifclear", name: "Очистить уведомления", icon: "delete_sweep", hint: "очистить уведомления", args: false, keywords: ["уведомления", "очистить"], run: null },
];

// fuzzyMatch(token, text): token — нечёткая подпоследовательность text без
// учёта регистра («wif» ⊂ «wifi» да, «vool» ⊂ «vol» нет — не хватает второй
// «o»). Пустой token не приходит (parseQuery отсекает).
function fuzzyMatch(token, text) {
  const t = token.toLowerCase();
  const s = text.toLowerCase();
  let from = 0;
  for (const ch of t) {
    const i = s.indexOf(ch, from);
    if (i === -1) return false;
    from = i + 1;
  }
  return true;
}

// resolveVerb(token): строка глагола или null. Точное совпадение первого
// токена с verb-строкой или keyword-ом — сильнее нечёткого (возврат сразу).
// Иначе глагол должен быть ЕДИНСТВЕННЫМ нечётким кандидатом среди verb-строк
// и keyword-ов: двусмысленно («b» → bright и bt) — не verb-режим, ранжировать
// будет fuzzy-слой (Task 2).
function resolveVerbIn(commands, token) {
  const t = String(token).toLowerCase();
  let candidate = null;
  for (const item of commands) {
    if (item.verb === t || item.keywords.indexOf(t) !== -1) return item.verb;
    const hit = fuzzyMatch(t, item.verb) || item.keywords.some(k => fuzzyMatch(t, k));
    if (hit) {
      if (candidate !== null) return null;
      candidate = item.verb;
    }
  }
  return candidate;
}

// resolveVerb(token): совместимость — резолв по встроенному REGISTRY.
function resolveVerb(token) {
  return resolveVerbIn(REGISTRY, token);
}

// parseQuery(query, opts) → {mode:"verb", verb, argsText}
//                         | {mode:"verbs", terms}
//                         | {mode:"fuzzy", terms}.
// Команды живут ТОЛЬКО за слэшем (2026-12-04, юзер: «команды не отображались,
// пока не напишешь /»): без «/» ввод — поиск по приложениям, реестр не
// участвует; «/» открывает список команд, «/vol 40» — глагол с аргументами.
// Первый токен (за слэшем) — кандидат в глаголы, остальное — его аргументы
// одним куском.
// opts (2026-12-04, commands.toml): массив команд ИЛИ {commands, aliases};
// без opts — встроенный REGISTRY. Алиас (aliases[token] === verb) подменяет
// токен ДО резолва; алиас на запуск уже живёт в commands как synthetic-verb.
// Пустой/нестроковый ввод → fuzzy с terms:"" (пустое состояние — MRU-порядок,
// обрабатывает Task 2, не парсер).
function parseQuery(query, opts) {
  let commands = REGISTRY;
  let aliases = {};
  if (Array.isArray(opts)) commands = opts;
  else if (opts !== null && typeof opts === "object") {
    if (Array.isArray(opts.commands)) commands = opts.commands;
    if (opts.aliases !== null && typeof opts.aliases === "object" && !Array.isArray(opts.aliases)) aliases = opts.aliases;
  }

  // Слэш — единственный вход в команды (мышечная память CommandMenu).
  // Без него — только приложения; «/» с пустым хвостом — весь список команд.
  let raw = typeof query === "string" ? query.trim() : "";
  const commandsMode = raw.startsWith("/");
  let trimmed = raw.replace(/^\/+/, "");
  if (trimmed === "") {
    return commandsMode ? { mode: "verbs", terms: "" } : { mode: "fuzzy", terms: "" };
  }
  if (!commandsMode) return { mode: "fuzzy", terms: trimmed };

  const m = trimmed.match(/^(\S+)\s*([\s\S]*)$/);
  const token = Object.prototype.hasOwnProperty.call(aliases, m[1]) ? String(aliases[m[1]]) : m[1];
  const verb = resolveVerbIn(commands, token);
  if (verb) return { mode: "verb", verb, argsText: m[2] };
  return { mode: "verbs", terms: trimmed };
}

// verbsIndex(): точные verb-строки в порядке REGISTRY. Копия, а не сам массив:
// потребители (Tab-дополнение Task 4, тесты) не должны мутать REGISTRY.
function verbsIndex() {
  return REGISTRY.map(item => item.verb);
}

if (typeof module !== "undefined") module.exports = { REGISTRY, parseQuery, verbsIndex, resolveVerb };
