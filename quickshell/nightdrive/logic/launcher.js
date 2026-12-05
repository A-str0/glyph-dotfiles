"use strict";

// Плоские строки результата командного лаунчера (план
// 2026-12-01-launcher-cmdline, Task 2): чистые функции без this — работают
// и в node --test, и в QML import (паттерн logic/wall.js).
// (QML-import: `import "../logic/launcher.js" as LauncherLogic`; node: require.)
//
// Standalone: require между logic-файлами сломал бы QML-import, поэтому
// registry/fuzzy/mru входят через deps (инъекции реальных функций — преемник
// DI-паттерна старого buildSections): deps.REGISTRY + deps.parseQuery
// (Registry), deps.score (FuzzyLogic.score), deps.sortList (Mru.sortList).
//
// Секционная модель v3 «HERO» (buildSections/чипы/буфер/markMatches)
// удалена: глагольный синтаксис + fuzzy-подложка, без плиток и секций.
//
// run: null во всех строках — реальную функцию подставляет QML-слой
// (RegistryHost, Task 3); строка идентифицирует себя парой id/kind.
// Формат id:
//   action — verb («lock») или «verb:argsText» («vol:40»);
//   arg    — «verb:значение» («vol:25», «wp:/путь/к/файлу.png»,
//            «wifi:ИмяСети», «bt:off» — выключение адаптера; заглушки:
//            скан — «wifi:__scan__»/«bt:__scan__» (по нему Task 3 запускает
//            netScan/btScan), пустая папка стен — «wp:__empty__»
//            (строка-информер, финальное ревью п.5);
//   app    — app.id («firefox», совместимо с launcher-mru.json).

// Пресеты аргументов (ruling Task 2): mute — только у vol.
const VOL_PRESETS = ["25", "50", "75", "+5", "-5", "mute"];
const BRIGHT_PRESETS = ["25", "50", "75", "+5", "-5"];
const SHOT_PRESETS = ["area", "screen", "win"];

// normalizeDeps(deps): гварды DI-входа. Пустые/кривые значения дают
// безопасные дефолты (пустые списки, нулевой score) — модуль не роняет
// QML-слой, недостающие инъекции дают пустой, но валидный результат.
function normalizeDeps(deps) {
  const d = deps !== null && typeof deps === "object" ? deps : {};
  const arr = v => (Array.isArray(v) ? v : []);
  const fn = (v, fallback) => (typeof v === "function" ? v : fallback);
  return {
    apps: arr(d.apps),
    walls: arr(d.walls),
    wifi: arr(d.wifi),
    bt: arr(d.bt),
    mru: d.mru !== null && typeof d.mru === "object" && !Array.isArray(d.mru) ? d.mru : {},
    wallThumb: d.wallThumb === true,
    netScan: fn(d.netScan, null),
    btScan: fn(d.btScan, null),
    // С 2026-12-04 команды приходят как deps.commands (merged commands.toml);
    // REGISTRY — старый ключ, остаётся для совместимости.
    REGISTRY: Array.isArray(d.commands) ? d.commands : arr(d.REGISTRY),
    parseQuery: fn(d.parseQuery, q => ({ mode: "fuzzy", terms: typeof q === "string" ? q.trim() : "" })),
    score: fn(d.score, () => null),
    sortList: fn(d.sortList, items => items.slice()),
  };
}

// actionRow(item, argsText): строка-действие глагола. Непустой argsText
// зашивается в id («vol:40»), пустой — голый verb («lock») — по нему Task 3
// distinguishes «выполнить с аргументом» от «глагол без аргумента».
function actionRow(item, argsText) {
  return {
    id: argsText ? `${item.verb}:${argsText}` : item.verb,
    icon: item.icon,
    // в списке показываем КОМАНДУ (глагол), не локализованное имя —
    // юзер учит синтаксис прямо из списка; описание — в hint.
    title: item.verb,
    hint: item.hint,
    thumb: "",
    kind: "action",
    run: null,
  };
}

// appRow(app): строка приложения. id = app.id — тот же ключ, что пишет MRU
// (launcher-mru.json), поэтому пустое состояние сортируется без маппинга.
function appRow(app) {
  return {
    id: app.id,
    icon: typeof app.icon === "string" ? app.icon : "",
    title: app.name,
    hint: "",
    thumb: "",
    kind: "app",
    run: null,
  };
}

// argRow(item, value, extra): строка-вариант аргумента. extra — поля
// варианта (title/thumb), hint наследуется от глагола.
function argRow(item, value, extra) {
  return Object.assign(
    { id: `${item.verb}:${value}`, icon: item.icon, title: value, hint: item.hint, thumb: "", kind: "arg", run: null },
    extra,
  );
}

// buildRows(query, deps) → Array<Row> ({id, icon, title, hint, thumb,
// kind:"action"|"app"|"arg", run:null}).
// Режимы (парсинг — deps.parseQuery, Task 1):
//   verb + args:false           → одна execute-строка, argsText игнорируется
//                                 (принуждение «без аргументов» — сторона QML, Task 3);
//   verb + params:true + argsText → одна строка-действие («vol 40» → «vol:40»),
//                                 свободный хвост уходит в exec (commands.toml);
//   verb + params:true, хвост пуст → один вариант из args-списка или голая
//                                 строка-действие (готовность принять хвост);
//   verb + args:true + argsText → одна строка-действие («vol 40» → «vol:40»);
//   verb + args:true, args пуст → ТОЛЬКО args-варианты (argsOptions);
//   verbs, terms пуст           → все команды в mru-порядке («/»);
//   verbs, terms непуст         → команды по скорингу («/гром»);
//   fuzzy, terms пуст           → приложения в mru-порядке (команд нет);
//   fuzzy, terms непуст         → приложения по скорингу (команд нет).
function buildRows(query, deps) {
  const d = normalizeDeps(deps);
  const parsed = d.parseQuery(query);
  if (parsed !== null && typeof parsed === "object" && parsed.mode === "verb") {
    const item = d.REGISTRY.find(i => i.verb === parsed.verb);
    if (!item) return [];
    if (item.params === true) {
      if (parsed.argsText) return [actionRow(item, parsed.argsText)];
      if (Array.isArray(item.args)) return presetRows(item, item.args);
      return [actionRow(item, "")];
    }
    if (!item.args) return [actionRow(item, "")];
    if (parsed.argsText) return [actionRow(item, parsed.argsText)];
    return argsOptions(item, d);
  }
  const terms = parsed !== null && typeof parsed === "object" && typeof parsed.terms === "string"
    ? parsed.terms
    : "";
  if (parsed !== null && typeof parsed === "object" && parsed.mode === "verbs") {
    if (terms === "") return commandRows("", d);
    return commandRows(terms, d);
  }
  if (terms === "") return emptyState(d);
  return fuzzyRows(terms, d);
}

// emptyState(d): пустой запрос (без «/») — только приложения, порядок mru
// (n по убыванию, при равенстве t по убыванию, невидимые в конце в исходном
// порядке; сортировку делает deps.sortList). Команды живут за «/».
function emptyState(d) {
  return d.sortList(d.apps.map(appRow), d.mru, r => r.id);
}

// commandRows(terms, d): список команд — «/» (terms "") или фильтр по
// скорингу («/гром», «/включи громкость» — reverse-скоринг по keyword).
// Сортировка — score по убыванию; равный score сохраняет порядок реестра.
function commandRows(terms, d) {
  if (terms === "") {
    return d.sortList(d.REGISTRY.map(item => actionRow(item, "")), d.mru, r => r.id);
  }
  const scored = [];
  for (const item of d.REGISTRY) {
    const s = rowScore(terms, item, d.score);
    if (s !== null) scored.push({ row: actionRow(item, ""), s });
  }
  return scored.sort((a, b) => b.s - a.s).map(e => e.row);
}

// fuzzyRows(terms, d): поиск без «/» — только приложения, ранжирование
// rowScore по убыванию (равный score сохраняет порядок).
function fuzzyRows(terms, d) {
  const scored = [];
  for (const app of d.apps) {
    const s = rowScore(terms, app, d.score);
    if (s !== null) scored.push({ row: appRow(app), s });
  }
  return scored.sort((a, b) => b.s - a.s).map(e => e.row);
}

// rowScore(terms, entry, score): лучший балл строки или null.
// Двунаправленный скоринг (ruling Task 2): forward score(terms, поле) — по
// полям name/hint/keywords (verb-строка вперёд бесполезна:
// score("vool","vol") = null); reverse score(поле, terms) — те же поля плюс
// verb-строка: «vool 4» находит vol через score("vol","vool 4") = 13,
// «включи громкость» — через score("громкость","включи громкость") = 59.
// Для приложений поле одно — name (в обе стороны).
function rowScore(terms, entry, score) {
  const isVerb = entry.verb !== undefined;
  const fields = [];
  if (isVerb) {
    fields.push(entry.name, entry.hint);
    if (Array.isArray(entry.keywords)) fields.push(...entry.keywords);
  } else {
    fields.push(entry.name);
  }
  let best = null;
  const consider = v => {
    if (v !== null && (best === null || v > best)) best = v;
  };
  for (const f of fields) if (typeof f === "string") consider(score(terms, f));
  if (isVerb) fields.unshift(entry.verb);
  for (const f of fields) if (typeof f === "string") consider(score(f, terms));
  return best;
}

// argsOptions(item, deps) → строки-варианты аргументов глагола (kind "arg").
// wp → «Random wallpaper» + стены (thumb = path при deps.wallThumb), пустой
// каталог — информер «Папка пуста — ~/Pictures/Wallpapers» (id wp:__empty__,
// финальное ревью п.5: нормальное состояние, не ошибка CLI);
// wifi/bt → сети/устройства, пусто → заглушка «сканирую…» с id
// «wifi:__scan__»/«bt:__scan__» (скан запускает Task 3 по этому id); bt —
// плюс «Выключить Bluetooth» (id bt:off, дизайн Goals «bt off»);
// vol/bright → пресеты 25/50/75/+5/-5 (+mute у vol); shot → area/screen/win.
function argsOptions(item, deps) {
  if (item === null || typeof item !== "object" || typeof item.verb !== "string") return [];
  const d = normalizeDeps(deps);
  // Свой список пресетов из commands.toml перекрывает встроенные ветки
  // (это же и переопределение «vol», и args новой команды).
  if (Array.isArray(item.args)) return presetRows(item, item.args);
  switch (item.verb) {
    case "wp": {
      const rows = [argRow(item, "random", { title: "Random wallpaper" })];
      for (const wall of d.walls) {
        if (wall === null || typeof wall !== "object") continue;
        rows.push(argRow(item, wall.path, {
          title: typeof wall.name === "string" ? wall.name : wall.path,
          thumb: d.wallThumb && typeof wall.path === "string" ? wall.path : "",
        }));
      }
      if (d.walls.length === 0) {
        rows.push(argRow(item, "__empty__", { title: "Папка пуста — ~/Pictures/Wallpapers" }));
      }
      return rows;
    }
    case "wifi":
      return deviceRows(item, d.wifi, d);
    case "bt": {
      const rows = deviceRows(item, d.bt, d);
      rows.push(argRow(item, "off", { title: "Выключить Bluetooth" }));
      return rows;
    }
    case "vol":
      return presetRows(item, VOL_PRESETS);
    case "bright":
      return presetRows(item, BRIGHT_PRESETS);
    case "shot":
      return presetRows(item, SHOT_PRESETS);
    default:
      return [];
  }
}

// deviceRows(item, list, d): строка на сеть/устройство (title = name,
// значение в id = name) или заглушка скана, если список пуст/кривой.
function deviceRows(item, list, d) {
  const entries = Array.isArray(list)
    ? list.filter(n => n !== null && typeof n === "object" && typeof n.name === "string")
    : [];
  if (entries.length === 0) {
    return [argRow(item, "__scan__", { title: "сканирую…" })];
  }
  return entries.map(n => argRow(item, n.name, { title: n.name }));
}

// presetRows(item, values): пресеты-аргументы. Строка — title = значение;
// объект {value, label} — в id уходит value, показываем label.
function presetRows(item, values) {
  return values.map(v => {
    if (v !== null && typeof v === "object" && typeof v.value === "string") {
      return argRow(item, v.value, { title: typeof v.label === "string" ? v.label : v.value });
    }
    return argRow(item, v);
  });
}

// resolveWallName(name, walls): ручной ввод «wp <имя>» → строка walls
// ({name, path, current}) или null (финальное ревью п.3: имя из ввода
// привязывается к той же стене, которую показывают строки-варианты).
// Точное имя без регистра сильнее подстроки; подстрока двунаправленная
// (имя ⊂ ввод — «unset» находит «sunset», или ввод ⊂ имя — «sunset.png»
// находит «sunset»); первый матч в порядке списка — детерминированно.
function resolveWallName(name, walls) {
  const q = typeof name === "string" ? name.trim().toLowerCase() : "";
  if (q === "" || !Array.isArray(walls)) return null;
  const valid = walls.filter(
    w => w !== null && typeof w === "object" && typeof w.name === "string" && w.name !== "",
  );
  for (const w of valid) if (w.name.toLowerCase() === q) return w;
  for (const w of valid) {
    const n = w.name.toLowerCase();
    if (n.indexOf(q) !== -1 || q.indexOf(n) !== -1) return w;
  }
  return null;
}

function selectedRow(currentItem) {
  if (currentItem === null || typeof currentItem !== "object") return null;
  const row = currentItem.row;
  return row !== null && typeof row === "object" ? row : null;
}

function completionForRow(row, verbTakesArgs) {
  if (row === null || typeof row !== "object") return null;
  if (row.kind === "app") return typeof row.title === "string" && row.title !== "" ? row.title : null;
  if ((row.kind !== "action" && row.kind !== "arg") || typeof row.id !== "string" || row.id === "") return null;
  if (row.kind === "arg" && (row.id.indexOf(":__scan__") !== -1 || row.id.indexOf(":__empty__") !== -1)) return null;

  const separator = row.id.indexOf(":");
  if (separator < 0) return row.kind === "action" ? "/" + row.id + (verbTakesArgs ? " " : "") : null;
  if (separator === 0 || separator === row.id.length - 1) return null;
  return "/" + row.id.slice(0, separator) + " " + row.id.slice(separator + 1);
}

function hasNoResults(query, rowCount) {
  return typeof query === "string" && query.trim() !== "" && rowCount === 0;
}

if (typeof module !== "undefined") {
  module.exports = { buildRows, argsOptions, resolveWallName, selectedRow, completionForRow, hasNoResults };
}
