"use strict";

// Настраиваемый реестр команд (спека
// docs/superpowers/specs/2026-12-04-commands-config-notifs-design.md).
// Чистые функции без this (паттерн logic/wall.js, logic/mru.js): работают
// и в node --test, и в QML import.
//
// mergeRegistry(builtin, cfg): встроенный REGISTRY + распарсенный
// commands.toml → { commands, aliases, errors }. Никогда не бросает:
// битые поля/команды уходят в errors, валидное — применяется (шелл не
// должен терять лаунчер из-за опечатки в конфиге).
//
// Алиасы двух видов (ruling юзера, m02162):
//   [aliases] v = "vol"     → aliases.v = "vol" (глагольный: parseQuery
//                              подменяет первый токен);
//   [aliases] ff = "firefox" → synthetic-команда {verb:"ff", exec:"firefox"}:
//                              значение не совпало с глаголом → это запуск.
//
// substitute(template, ctx): подстановка плейсхолдеров exec-строки:
//   {{arg}}   — выбранный вариант/хвост ("vol 40" → "40");
//   {{args}}  — весь хвост (фолбэк {{arg}});
//   {{query}} — сырой ввод лаунчера;
//   {{1}}..{{9}} — слова хвоста (пробельное разделение).
// Значения подставляются сырым текстом — кавычки/экранирование остаются
// на совести автора команды (документировано в README).

function isObject(v) {
  return v !== null && typeof v === "object" && !Array.isArray(v);
}

function isNonEmptyString(v) {
  return typeof v === "string" && v.trim() !== "";
}

// normalizeArgs(v): true | false | список пресетов. Пресет — строка или
// объект {label, value} (value без пробелов — это подставляется в {{arg}}).
function normalizeArgs(v, verb, errors) {
  if (v === true || v === false) return v;
  if (!Array.isArray(v)) {
    errors.push("commands." + verb + ".args: ожидался true/false/список");
    return undefined;
  }
  const out = [];
  for (const item of v) {
    if (isNonEmptyString(item)) out.push(item.trim());
    else if (isObject(item) && isNonEmptyString(item.value)) {
      out.push({
        value: item.value.trim(),
        label: isNonEmptyString(item.label) ? item.label : item.value.trim(),
      });
    } else errors.push("commands." + verb + ".args: пресет должен быть строкой или {label, value}");
  }
  if (v.length > 0 && out.length === 0) return undefined;
  return out;
}

function normalizeKeywords(v, verb, errors) {
  if (!Array.isArray(v)) {
    errors.push("commands." + verb + ".keywords: ожидался список строк");
    return undefined;
  }
  const out = v.filter(isNonEmptyString).map(s => s.trim());
  if (out.length !== v.length) {
    errors.push("commands." + verb + ".keywords: пустые/нестроковые элементы пропущены");
  }
  return out;
}

function cloneCommand(c) {
  return {
    verb: c.verb,
    name: c.name,
    icon: c.icon,
    hint: c.hint,
    args: c.args,
    keywords: Array.isArray(c.keywords) ? c.keywords.slice() : [],
    params: c.params === true,
    exec: typeof c.exec === "string" && c.exec !== "" ? c.exec : null,
    keepOpen: c.keepOpen === true,
    status: typeof c.status === "string" ? c.status : "",
    run: c.run !== undefined ? c.run : null,
  };
}

// applyFields(cmd, entry, verb, errors): поля файла поверх команды. exec
// перекрывает нативную реализацию (приоритет exec решает RegistryHost).
function applyFields(cmd, entry, verb, errors) {
  if (entry.icon !== undefined) {
    if (isNonEmptyString(entry.icon)) cmd.icon = entry.icon.trim();
    else errors.push("commands." + verb + ".icon: ожидалась строка");
  }
  if (entry.name !== undefined) {
    if (isNonEmptyString(entry.name)) cmd.name = entry.name.trim();
    else errors.push("commands." + verb + ".name: ожидалась строка");
  }
  if (entry.hint !== undefined) {
    if (isNonEmptyString(entry.hint)) cmd.hint = entry.hint.trim();
    else errors.push("commands." + verb + ".hint: ожидалась строка");
  }
  if (entry.keywords !== undefined) {
    const kw = normalizeKeywords(entry.keywords, verb, errors);
    if (kw !== undefined) cmd.keywords = kw;
  }
  if (entry.args !== undefined) {
    const a = normalizeArgs(entry.args, verb, errors);
    if (a !== undefined) cmd.args = a;
  }
  if (entry.params !== undefined) {
    if (typeof entry.params === "boolean") cmd.params = entry.params;
    else errors.push("commands." + verb + ".params: ожидался true/false");
  }
  if (entry.exec !== undefined) {
    if (isNonEmptyString(entry.exec)) cmd.exec = entry.exec;
    else errors.push("commands." + verb + ".exec: ожидалась непустая строка");
  }
  if (entry.keep_open !== undefined) {
    if (typeof entry.keep_open === "boolean") cmd.keepOpen = entry.keep_open;
    else errors.push("commands." + verb + ".keep_open: ожидался true/false");
  }
  if (entry.status !== undefined) {
    if (typeof entry.status === "string") cmd.status = entry.status;
    else errors.push("commands." + verb + ".status: ожидалась строка");
  }
}

function mergeRegistry(builtin, cfg) {
  const errors = [];
  const list = Array.isArray(builtin) ? builtin.filter(c => isObject(c) && isNonEmptyString(c.verb)).map(cloneCommand) : [];
  const map = new Map(list.map(c => [c.verb, c]));

  let config = cfg;
  if (config !== null && config !== undefined && !isObject(config)) {
    errors.push("commands.toml: корень должен быть таблицей");
    config = null;
  }

  // --- [commands] ---
  const commandsCfg = config !== null && config !== undefined && config.commands !== undefined ? config.commands : null;
  if (config !== null && config !== undefined && config.commands !== undefined && !isObject(commandsCfg)) {
    errors.push("commands.toml: [commands] должен быть таблицей");
  }
  if (isObject(commandsCfg)) {
    for (const verb of Object.keys(commandsCfg)) {
      const entry = commandsCfg[verb];
      if (!isNonEmptyString(verb) || /\s/.test(verb)) {
        errors.push("commands: имя команды не должно содержать пробелов");
        continue;
      }
      if (!isObject(entry)) {
        errors.push("commands." + verb + ": ожидалась таблица");
        continue;
      }
      const existing = map.get(verb);
      if (entry.disable === true) {
        if (existing) map.delete(verb);
        else errors.push("commands." + verb + ": disable для несуществующей команды");
        continue;
      }
      if (entry.disable !== undefined && typeof entry.disable !== "boolean") {
        errors.push("commands." + verb + ".disable: ожидался true/false");
      }
      if (existing) {
        applyFields(existing, entry, verb, errors);
        continue;
      }
      // Новая команда: без exec запускать нечего.
      if (!isNonEmptyString(entry.exec)) {
        errors.push("commands." + verb + ": новой команде нужен exec");
        continue;
      }
      const cmd = cloneCommand({
        verb,
        name: verb,
        icon: "terminal",
        hint: entry.exec,
        args: true,
        keywords: [],
        params: true,
        exec: null,
      });
      applyFields(cmd, entry, verb, errors);
      // applyFields мог не применить кривые значения — база уже валидна.
      cmd.exec = entry.exec;
      map.set(verb, cmd);
    }
  }

  // --- [aliases] ---
  const aliases = {};
  const aliasesCfg = config !== null && config !== undefined && config.aliases !== undefined ? config.aliases : null;
  if (config !== null && config !== undefined && config.aliases !== undefined && !isObject(aliasesCfg)) {
    errors.push("commands.toml: [aliases] должен быть таблицей");
  }
  if (isObject(aliasesCfg)) {
    for (const alias of Object.keys(aliasesCfg)) {
      const target = aliasesCfg[alias];
      if (!isNonEmptyString(alias) || /\s/.test(alias)) {
        errors.push("aliases: имя алиаса не должно содержать пробелов");
        continue;
      }
      if (!isNonEmptyString(target)) {
        errors.push("aliases." + alias + ": ожидалась непустая строка");
        continue;
      }
      if (map.has(alias)) {
        errors.push("aliases." + alias + ": конфликт с существующей командой");
        continue;
      }
      const resolved = target.trim();
      if (map.has(resolved)) {
        aliases[alias] = resolved;
        continue;
      }
      // Не глагол — алиас на запуск: synthetic-команда.
      const cmd = cloneCommand({
        verb: alias,
        name: alias,
        icon: "terminal",
        hint: resolved,
        args: true,
        keywords: [],
        params: true,
        exec: resolved,
      });
      map.set(alias, cmd);
    }
  }

  return { commands: Array.from(map.values()), aliases, errors };
}

function substitute(template, ctx) {
  if (typeof template !== "string") return "";
  const c = isObject(ctx) ? ctx : {};
  const arg = typeof c.arg === "string" ? c.arg : "";
  const args = typeof c.args === "string" ? c.args : arg;
  const query = typeof c.query === "string" ? c.query : "";
  const words = args.split(/\s+/).filter(Boolean);
  return template.replace(/\{\{\s*([A-Za-z0-9_]+)\s*\}\}/g, (m, key) => {
    if (key === "arg") return arg;
    if (key === "args") return args;
    if (key === "query") return query;
    if (/^[1-9]$/.test(key)) {
      const w = words[Number(key) - 1];
      return w === undefined ? "" : w;
    }
    return m;
  });
}

if (typeof module !== "undefined") module.exports = { mergeRegistry, substitute };
