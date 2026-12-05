"use strict";

// MRU лаунчера (D5, task 14): сортировка приложений и /-команд по частоте
// и свежести запусков. Чистые функции без this — работают и в node --test,
// и в QML import (QML: `import "../logic/mru.js" as Mru`; node: require).
//
// Формат состояния (файл ~/.local/state/nightdrive/launcher-mru.json):
//   { "lock": { "n": 3, "t": 1714520000000 }, ... } — n: сколько раз запущено,
// t: timestamp последнего запуска (Date.now()).
//
// Роли по брифу: load() — здесь парсинг текста; чтение файла делает FileView
// в shell.qml (onLoaded → load(text())). save() — сериализация; запись делает
// FileView (setText(save(map))). record(id)/sortList(items) — чистые функции.

// load(text): JSON-текст → map. Битый/чужой JSON и кривые записи — молча
// отбрасываются: файл состояния не должен ронять живой шелл.
function load(text) {
  if (typeof text !== "string" || text === "") return {};
  let data;
  try {
    data = JSON.parse(text);
  } catch (e) {
    return {};
  }
  if (data === null || typeof data !== "object" || Array.isArray(data)) return {};
  const out = {};
  for (const id of Object.keys(data)) {
    const v = data[id];
    // "__proto__" через обычное присвоение загрязнил бы прототип (файл —
    // недоверенный ввод); запись пропускаем.
    if (id === "__proto__") continue;
    if (v === null || typeof v !== "object" || Array.isArray(v)) continue;
    if (!Number.isFinite(v.n) || !Number.isFinite(v.t)) continue;
    out[id] = { n: v.n, t: v.t };
  }
  return out;
}

// save(map): map → JSON-строка для FileView.setText.
function save(map) {
  return JSON.stringify(map && typeof map === "object" ? map : {});
}

// record(map, id, ts): новый map с { n+1, t: ts } для id. Вход не мутируется
// (QML-биндинги должны увидеть замену объекта, а не тихое изменение).
function record(map, id, ts) {
  const prev = (map && typeof map === "object" && map[id]) || { n: 0, t: 0 };
  const out = Object.assign({}, map || {});
  out[id] = {
    n: Number.isFinite(prev.n) ? prev.n + 1 : 1,
    t: Number.isFinite(ts) ? ts : 0,
  };
  return out;
}

// sortList(items, map, idFn): сортировка по n по убыванию, при равенстве —
// по t по убыванию; неизвестные id (n=0, t=0) идут после известных, при
// равных ключах сохраняется текущий порядок (Array.sort стабилен). Вход
// не мутируется — ListView лучше реагирует на новый массив.
function sortList(items, map, idFn) {
  if (!Array.isArray(items)) return [];
  const counts = map && typeof map === "object" ? map : {};
  return items.slice().sort((a, b) => {
    const ca = counts[idFn(a)] || { n: 0, t: 0 };
    const cb = counts[idFn(b)] || { n: 0, t: 0 };
    if (ca.n !== cb.n) return cb.n - ca.n;
    if (ca.t !== cb.t) return cb.t - ca.t;
    return 0;
  });
}

if (typeof module !== "undefined") module.exports = { load, save, record, sortList };
