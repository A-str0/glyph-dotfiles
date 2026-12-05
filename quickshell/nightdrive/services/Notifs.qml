pragma Singleton

import Quickshell
import Quickshell.Services.Notifications
import QtQuick

import "../logic/notifs.js" as NotifsLogic

// DBus-сервер уведомлений: захватывает org.freedesktop.Notifications
// (mako заглушён: systemd-unit замаскирован + user-override DBus-сервиса,
// см. brief Step 1). Хранит историю (макс. 50), считает неразобранные
// критичные, рассылает incoming для островка.
// Item, а не QtObject: QtObject не имеет default property и не принимает
// детей-объектов (NotificationServer) — на этом падает компиляция синглтона
// (см. SysInfo.qml).
Item {
    id: root

    // История: новые спереди, максимум 50 (см. logic/notifs.js); переназначается
    // иммутабильно (pushHistory/removeById/markClosed возвращают новые массивы) —
    // отсюда change-signal для байндингов истории (список уведомлений).
    property var history: []

    // Критичные неразобранные — источник blood-точки. Считаем по live, не по
    // истории: история режется cap'ом 50 и 51-е+ неразобранное критичное теряло
    // точку; live-слот уходит только при dismiss/closeNotif («точка до разбора»).
    readonly property int criticalCount: NotifsLogic.countLiveCritical(live)

    // Total of unhandled live slots; consumed by the collapsed pill and panel.
    // семантика «до разбора», что у blood-точки.
    readonly property int liveCount: Object.keys(live).length

    // Живые tracked-уведы: id → { object: Notification, critical } — для
    // dismiss/invokeDefault/criticalCount; переназначается иммутабельно
    // (trackLive/untrackLive) — отсюда change-signal для criticalCount.
    property var live: ({})

    // Новая (или заменённая replaces_id) уведа; entry — та же запись, что в history[0].
    signal incoming(var entry)

    NotificationServer {
        bodySupported: true
        actionsSupported: true
        persistenceSupported: true

        onNotification: n => {
            n.tracked = true;
            const entry = {
                id: n.id,
                appName: n.appName,
                summary: n.summary,
                body: n.body,
                critical: n.urgency === NotificationUrgency.Critical,
                closed: false,
            };
            // Замена (replaces_id) приносит тот же объект — reconnect не нужен.
            const slot = root.live[n.id];
            if (!slot || slot.object !== n) {
                // Старый объект может закрыться, когда его id уже переиспользован
                // новой уведой: помечаем закрытие только если в live лежит он сам.
                n.closed.connect(() => {
                    if (root.live[n.id] && root.live[n.id].object === n)
                        root.closedNotif(n.id);
                });
            }
            root.live = NotifsLogic.trackLive(root.live, n, entry.critical);
            root.history = NotifsLogic.pushHistory(root.history, entry, 50);
            root.incoming(entry);
        }
    }

    // Уведа ушла сама (expire/клиентский close): слот уходит из live (точка
    // гаснет), запись в истории помечается closed=true и остаётся в истории.
    function closedNotif(id) {
        root.live = NotifsLogic.untrackLive(root.live, id);
        root.history = NotifsLogic.markClosed(root.history, id);
    }

    // Убрать из истории + закрыть живую уведу (если ещё открыта). Точка blood
    // гаснет: слот уходит из live, запись — из истории.
    function dismiss(id) {
        const slot = root.live[id];
        root.live = NotifsLogic.untrackLive(root.live, id);
        if (slot)
            slot.object.dismiss();
        root.history = NotifsLogic.removeById(root.history, id);
    }

    // Default-action уведы (клик по строке истории); dismiss делает вызывающий.
    function invokeDefault(id) {
        const slot = root.live[id];
        if (!slot)
            return;
        const action = NotifsLogic.findDefaultAction(slot.object.actions);
        if (action)
            action.invoke();
    }

    // Clear all from the expanded panel: close every live slot
    // (каждый .dismiss() — клиент узнаёт о закрытии) и вычистить историю.
    // Аналог «dismiss all» для собственного сервера (mako замаскирован).
    // Отложенные closed → closedNotif() успевают до реассайна или no-op
    // на пустых — конечное состояние в любом порядке одно: live = {},
    // history = []. Иммутабельное присваивание даёт change-signal биндингам.
    function dismissAll() {
        for (const id of Object.keys(root.live)) {
            const slot = root.live[id];
            if (slot)
                slot.object.dismiss();
        }
        root.live = {};
        root.history = [];
    }
}
