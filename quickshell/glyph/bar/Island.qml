import Quickshell
import QtQuick

import "../services" 1.0
import "../theme" 1.0
import "../ui" 1.0

// Centered top island: collapsed RAM/status/clock pill; hover expands a
// labeled control center downward. Geometry (width/height)
// читает Frame.qml для input-маски, поэтому корень — Item с явными размерами.
Item {
    id: root

    // Публичный контракт (см. brief): expanded — факт ховера.
    property bool expanded: false
    // Launcher replaces the normal island contents on its focused screen.
    property bool launcherActive: false
    // Критичные неразобранные уведомления — заполнен синглтоном Notifs (Task 5).
    readonly property int criticalCount: Notifs.criticalCount
    // Уведа, показываемая в состоянии notification (Task 5); null — нечего показывать.
    property var currentNotif: null
    // state — встроенное строковое свойство Item: "collapsed" | "expanded" |
    // "expandedNotif" | "notification" (Task 5, Q7). По рекомендации ревью T3:
    // обычные явные set вместо байндинга — переходы управляются событиями
    // (hover/incoming/таймер).
    state: "collapsed"

    // Launcher remains shell-wide; this expanded panel is presentation-only.

    // Свёрнутая высота = верхняя рамка + 18 px свисания (brief).
    readonly property int collapsedHeight: Theme.frameWidth + 18
    // Expanded dimensions follow the status, tray and notification areas.
    readonly property int expandedWidth: Math.round(panel.implicitWidth) + 2 * padding
    readonly property int expandedHeight: Math.round(panel.implicitHeight) + 2 * padding
    readonly property int padding: 12

    // The collapsed pill shows RAM as its only resource value.
    readonly property color ramColor: SysInfo.mem > 90 ? Theme.neon : Theme.steel

    // Текущая уведа показывается (состояние notification, есть запись).
    readonly property bool notifShown: state === "notification" && currentNotif !== null
    // Зазор между уведой и часами.
    readonly property int slotGap: 10
    // Ховер по уведе: карточка раскрывается (до 10 строк), панель НЕ
    // открывается, таймер жизни стоит на паузе.
    property bool notifHovered: false
    // Остаток жизни уведа, когда курсор ушёл (резюм после 800 мс).
    property real notifRemaining: 4000
    property real notifDeadline: 0

    // endNotification(): разбор/истечение — пилюля возвращается к легенде
    // (или панель остаётся, если островок раскрыт).
    function endNotification() {
        notifHovered = false;
        notifTimer.stop();
        notifLeaveTimer.stop();
        currentNotif = null;
        state = expanded ? "expanded" : "collapsed";
    }

    // Свёрнутая ширина (D3): слоты прижаты к краям, часы мёртво по центру —
    // пилюля симметрична: width = 2·halfSpan. Без перекрытия часов со слотами:
    // половина пилюли = padding + слот + зазор + половина часов (ширина
    // кратна контенту, не «минимально достаточная»). В notification левая
    // половина удлиняется на строку уведы (фикс. 220px — ширина стабильна
    // в шторме, Review Focus 2).
    readonly property real maxSlotWidth: Math.max(ramSlot.implicitWidth,
        statusSlot.visible ? statusSlot.implicitWidth : 0)
    readonly property real halfSpan: padding + maxSlotWidth + slotGap + clockText.width / 2
    // В notification геометрию диктует карточка уведа (ширина 460, ховер 560;
    // высота по числу строк 1–3 / 1–10) — пилюля «заполняется» уведой.
    width: launcherActive ? 2 * halfSpan
        : (expanded ? expandedWidth : (notifShown ? notifBar.implicitWidth : 2 * halfSpan))
    height: launcherActive ? collapsedHeight
        : (expanded ? expandedHeight : (notifShown ? notifBar.implicitHeight : collapsedHeight))

    // Q4: раскрытие/сворачивание — ease-out 150 ms (не spring): «тихий» темп,
    // морф ширины живьём двигает fillets Frame.qml (биндинг islandWidth читает
    // island.width каждый кадр, D2 — сохранился).
    Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
    Behavior on height { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }

    // Счётчики SysInfo: с D3 RAM% живёт и на свёрнутой пилюле — поллинг
    // /proc (2 s, два мелких файла) больше не привязан к expanded; нагрузка
    // по-прежнему ~0% CPU (smoke-требование T4).
    // Binding инстансится на каждый экран; последняя запись выигрывает —
    // ок, пока значение одно.
    Binding {
        target: SysInfo
        property: "active"
        value: true
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Component.onCompleted: Net.refresh()

    // Ховер отслеживает весь островок (родительский Item целиком —
    // PointerHandler не имеет anchors и следит за parent по умолчанию).
    HoverHandler {
        id: hover
        enabled: !root.launcherActive
        onHoveredChanged: {
            if (hover.hovered) {
                collapseTimer.stop();
                notifLeaveTimer.stop();
                if (root.notifShown) {
                    // Карточка уведа раскрывается вместо панели; жизнь — на паузе,
                    // пока курсор внутри (спека п.2).
                    root.notifHovered = true;
                    root.notifRemaining = Math.max(300, root.notifDeadline - Date.now());
                    notifTimer.stop();
                } else {
                    root.expanded = true;
                }
            } else if (root.notifShown) {
                root.notifHovered = false;
                notifLeaveTimer.restart();
            } else {
                collapseTimer.restart();
            }
        }
    }

    // Задержка схлопывания — курсор успевает переехать с пилюли в раскрытую панель.
    Timer {
        id: collapseTimer
        interval: 300
        repeat: false
        onTriggered: root.expanded = false
    }

    // state — явные set (см. выше): hover открывает/закрывает панель,
    // notification-состояние включается только на свёрнутом островке;
    // Q3: схлопывание закрывает и разворот уведомлений (тихий HUD).
    onExpandedChanged: {
        state = expanded ? "expanded" : "collapsed";
        if (!expanded)
            panel.notifsOpen = false;
    }

    // New notification: while expanded it appears in the notification area;
    // while collapsed it fills the pill. Repeated notifications replace the
    // slot and restart its timer. History remains in the panel.
    Connections {
        target: Notifs

        function onIncoming(entry) {
            root.currentNotif = entry;
            root.notifRemaining = 4000;
            root.notifDeadline = Date.now() + 4000;
            if (root.state === "expanded" || root.state === "expandedNotif")
                root.state = "expandedNotif";
            else
                root.state = "notification";
            // Пока курсор на карточке — не запускаем обратный отсчёт.
            if (!root.notifHovered) {
                notifTimer.interval = 4000;
                notifTimer.restart();
            }
        }
    }

    // Уведа видна 4 s, потом слот/пилюля возвращаются к легенде (или островок
    // остаётся раскрытым под ховером).
    Timer {
        id: notifTimer
        repeat: false
        onTriggered: root.endNotification()
    }

    // Курсор ушёл с карточки: 800 мс на возврат, затем — остаток жизни.
    Timer {
        id: notifLeaveTimer
        interval: 800
        repeat: false
        onTriggered: {
            if (!root.notifShown || root.notifHovered) return;
            const rest = Math.max(300, root.notifRemaining);
            root.notifDeadline = Date.now() + rest;
            notifTimer.interval = rest;
            notifTimer.restart();
        }
    }

    // Клик по свёрнутому островку раскрывает панель с историей (mouse-hover
    // уже раскрывает; клик — фолбэк, см. brief Step 3).
    TapHandler {
        enabled: !root.launcherActive
        onTapped: {
            // Уведа-карточка сама решает клики (default-действие/close).
            if (root.notifShown) return;
            if (!root.expanded) {
                collapseTimer.stop();
                root.expanded = true;
            }
        }
    }

    // Фон островка: один скруглённый прямоугольник; clip прячет панель в свёрнутом виде.
    // E1 (task 19.1): вместо плоских чернил — вертикальный градиент чуть
    // светлее сверху/темнее снизу — глубина; E2 — 1px подсветка верхнего края.
    Rectangle {
        id: bg
        anchors.fill: parent
        radius: Theme.radius
        clip: true
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0; color: Theme.islandTop }
            GradientStop { position: 1; color: Theme.islandBottom }
        }

        // E2 (task 19.1): 1px подсветка верхнего края (paper@0.06) — свет
        // падает сверху; внутр. отступ на радиус, чтобы не задирать скруглённые
        // углы.
        Rectangle {
            anchors.top: parent.top
            x: Theme.radius
            width: parent.width - 2 * Theme.radius
            height: 1
            color: Qt.alpha(Theme.paper, 0.06)
        }

        // Collapsed pill: labeled RAM left, count or network state right,
        // with the clock fixed to the geometric center. The battery gauge
        // stays on the frame so its percentage is not duplicated here.
        Item {
            id: collapsedBar
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: parent.width
            visible: !root.launcherActive

            // Collapsed row hides while the panel or notification card is shown.
            Item {
                id: legendBar
                anchors.fill: parent
                opacity: root.expanded || root.notifShown ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: 80 } }
                visible: opacity > 0.01

            // RAM (левый слот): иконка memory + проценты.
            Row {
                id: ramSlot
                anchors.left: parent.left
                anchors.leftMargin: root.padding
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                MaterialIcon {
                    name: "memory"
                    pixelSize: 16
                    color: root.ramColor
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: Math.round(SysInfo.mem) + "%"
                    color: root.ramColor
                    font.family: Theme.displayFont
                    font.weight: Theme.fontNumberWeight
                    font.pixelSize: 15
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            // Часы — мёртвый центр пилюли (D3).
            Text {
                id: clockText
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatDateTime(clock.date, "hh:mm")
                color: Theme.paper
                font.family: Theme.displayFont
                font.weight: Theme.fontNumberWeight
                font.pixelSize: 15
            }

            // Notifications take priority; otherwise show the playing track.
            // An empty slot is invisible but still balanced against the RAM slot.
            Row {
                id: statusSlot
                anchors.right: parent.right
                anchors.rightMargin: root.padding
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                visible: Notifs.liveCount > 0 || panel.collapsedTrackTitle !== ""

                MaterialIcon {
                    name: Notifs.liveCount > 0 ? "notifications" : "music_note"
                    pixelSize: 16
                    color: Notifs.liveCount > 0
                        ? (Notifs.criticalCount > 0 ? Theme.blood : Theme.steel)
                        : Theme.plasma
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: Notifs.liveCount > 0
                        ? String(Notifs.liveCount) : panel.collapsedTrackTitle
                    width: Notifs.liveCount > 0 ? implicitWidth : Math.min(implicitWidth, 140)
                    elide: Text.ElideRight
                    color: Notifs.liveCount > 0
                        ? (Notifs.criticalCount > 0 ? Theme.blood : Theme.steel)
                        : Theme.paper
                    font.family: Theme.displayFont
                    font.weight: Notifs.liveCount > 0 ? Theme.fontNumberWeight : Font.Normal
                    font.pixelSize: Notifs.liveCount > 0 ? 15 : 12
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            } // legendBar

            // Уведа-карточка: заполняет пилюлю целиком; ховер раскрывает до
            // 10 строк (notifHovered), клик — default-действие, close — разбор.
            NotifBar {
                id: notifBar
                anchors.fill: parent
                notif: root.currentNotif
                expanded: root.notifHovered
                opacity: root.notifShown ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 100 } }
                visible: opacity > 0.01
                onDismissed: root.endNotification()
            }
        }

        // Раскрытое содержимое; внутренние поля = padding островка. Панель
        // живёт с постоянным верхним отступом padding (Q7): в свёрнутом виде
        // её прячет opacity-гейт, а не позиция — переход expanded⇄collapsed
        // без прыжка якорей.
        IslandPanel {
            id: panel
            anchors.top: parent.top
            anchors.topMargin: root.padding
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: root.padding
            anchors.rightMargin: root.padding
            anchors.bottomMargin: root.padding
            clockDate: clock.date
            // Live preview is shown while the expanded notification is active.
            notifSlot: root.state === "expandedNotif" ? root.currentNotif : null
            // Q4: панель появляется/гаснет 80 ms; visible-гейт прячет её после
            // затухания (и не раньше — иначе фейд не виден).
            opacity: root.expanded ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 80 } }
            visible: !root.launcherActive && opacity > 0.01
        }
    }
}
