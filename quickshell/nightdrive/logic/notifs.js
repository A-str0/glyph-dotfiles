// Чистые функции истории уведомлений без this — работают и в node --test, и в QML import.
// (QML-import: `import "../logic/notifs.js" as NotifsLogic`; node: `require("./logic/notifs.js")`.)

// Запись истории: { id, appName, summary, body, critical, closed }.
// critical — urgency критичное; closed — уведа ушла сама (expire/клиентский close),
// в отличие от dismiss запись из истории при этом не удаляется.

// Новая запись спереди; тот же id — дубль не создаётся, запись обновляется и
// поднимается наверх (replaces_id); обрезка до cap (свежие выживают).
function pushHistory(history, entry, cap) {
  const rest = (history || []).filter(e => e.id !== entry.id);
  return [entry].concat(rest).slice(0, cap);
}

// Убрать запись по id (dismiss). Нет совпадения — без потерь (идемпотентно).
function removeById(history, id) {
  return (history || []).filter(e => e.id !== id);
}

// Уведа ушла сама: пометить closed, не удаляя запись из истории.
// Оригинальные объекты не мутируются (делегаты читают старый массив);
// id не найден (dismiss успел раньше) — возвращается тот же массив.
function markClosed(history, id) {
  const list = history || [];
  if (!list.some(e => e.id === id)) return list;
  return list.map(e => (e.id === id && !e.closed) ? Object.assign({}, e, { closed: true }) : e);
}

// Живые tracked-уведы — иммутабельные операции над картой id → { object, critical }.
// QML var-свойству нужен НОВЫЙ объект: мутация карты не даёт change-signal,
// и байндинг criticalCount не пересчитался бы.

// Добавить/заменить слот (replaces_id приносит тот же object — слот обновляется).
function trackLive(live, object, critical) {
  const next = Object.assign({}, live || {});
  next[object.id] = { object, critical };
  return next;
}

// Убрать слот по id; нет совпадения (dismiss успел раньше) — тот же объект.
function untrackLive(live, id) {
  if (!live || !live.hasOwnProperty(id)) return live;
  const next = Object.assign({}, live);
  delete next[id];
  return next;
}

// Критичные неразобранные — источник blood-точки островка. Считаем по live,
// а не по истории: история режется cap'ом 50 и 51-е+ неразобранное критичное
// теряло точку. Слот уходит из live только при dismiss/closeNotif —
// семантика «точка до разбора».
function countLiveCritical(live) {
  let count = 0;
  const map = live || {};
  for (const id in map) {
    if (map[id] && map[id].critical) count++;
  }
  return count;
}

// Default-action уведы (freedesktop spec: identifier "default").
// QList<Object*> в QML — array-like без методов Array: только length + [i].
function findDefaultAction(actions) {
  if (!actions) return null;
  for (let i = 0; i < actions.length; i++) {
    if (actions[i] && actions[i].identifier === "default") return actions[i];
  }
  return null;
}

// QML-движок не имеет module/require — guard делает модуль безопасным для обоих миров.
if (typeof module !== "undefined") module.exports = { pushHistory, removeById, markClosed, trackLive, untrackLive, countLiveCritical, findDefaultAction };
