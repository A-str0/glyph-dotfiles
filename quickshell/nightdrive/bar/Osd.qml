import Quickshell
import Quickshell.Wayland
import QtQuick

import "../logic/osd.js" as OsdLogic
import "../services" 1.0
import "../theme" 1.0
import "../ui" 1.0

// OSD-поповеры у шкал (Q7, замена центральной пилюли Q6): ОДНА панель-окно
// (пустая маска — полностью click-through), внутри ДВА поповера — по одному
// на шкалу рамки. Показывается тот, чей kind пришёл: brightness → левый под
// левым пробегом (x ≈ угол шкалы), volume/mute/mic → правый зеркально.
// Компактнее прежней пилюли: иконка 18 + бар 90 + процент. Появление (task
// 19.1 D) — слайд из угла островка рамки + fade 160ms OutCubic; скрытие —
// обратный слайд в угол + fade 120ms после 1.5s покоя (как в Q6). mic —
// правый поповер без бара: иконка mic/mic_off +
// «N%»/«off». По образцу Frame.qml: visible — гейт точного нуля после
// fade-out (слой размапливается между показами).
PanelWindow {
    id: root

    // quickshell PanelWindow-anchors — только булевы top/left/right (без
    // horizontalCenter): привязываемся к трем кромкам, поповеры — к левому/
    // правому краю окна. Маска пустая, поэтому полноширинное окно не ловит ввод.
    anchors {
        top: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    margins.top: Theme.frameWidth + 8

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "nightdrive-osd"
    // Клавиатура OSD не нужна — фокус не запрашиваем (по умолчанию None).

    color: "transparent"

    // ПУСТАЯ маска ввода: ни один пиксель окна не ловит клики/колесо.
    mask: Region {}

    // Высота окна = поповер + ход слайда до угла островка: перевод во время
    // анимации увозит пилюлю ниже позиции покоя, окно должно её накрывать
    // (маска пустая — лишняя высота ввод не ловит). implicitHeight, не height:
    // явный height на корне WlrLayershell deprecated (task 19.1).
    implicitHeight: leftPop.height
        + Math.max(0, root.islandHeight - root.margins.top)

    // Геометрия островка рамки (task 19.1 D) — стартовая точка слайда
    // поповеров. Прокидывается из Frame-делегата через shell.qml;
    // 0 = геометрия ещё не приехала — слайды выключены (guard).
    property real islandWidth: 0
    property real islandHeight: 0

    // Показ: надж → activeSide(kind) + перезапуск таймера покоя (очередь не
    // копится, повторные наджи обновляют значение); 1.5s без наджей → fade.
    property bool shown: false
    // Текущий kind наджа ("volume"|"mute"|"mic"|"brightness") — для display().
    property string kind: "volume"
    // Какой поповер активен ("left" | "right" | null); kind проходит isKnown
    // в Connections, side(null-kind) не показывается вовсе.
    readonly property string activeSide: OsdLogic.side(root.kind)

    // Окно видно, пока хоть один поповер не прозрачен (fade-out до нуля —
    // слой размапливается между показами).
    visible: leftPop.opacity > 0.01 || rightPop.opacity > 0.01

    Connections {
        target: Hud

        function onOsdSignal(kind) {
            // Неизвестный kind (опечатка в binds.kdl) — пустого поповера не будет.
            if (!OsdLogic.isKnown(kind)) return;
            // The visible frame owns brightness/volume for this output.
            if (kind !== "mic" && root.screen && !Niri.frameHidden(root.screen.name)) {
                root.shown = false;
                return;
            }
            root.kind = kind;
            root.shown = true;
            hideTimer.restart();
        }
    }

    Timer {
        id: hideTimer
        interval: OsdLogic.HOLD_MS
        running: false
        repeat: false
        onTriggered: root.shown = false
    }

    // Срез синглтонов на текущий момент: display() живой — пока поповер виден,
    // значение бара следует за сервисом (refresh из наджа прилетает асинхронно).
    // INFO/accent теперь снапшотятся внутри каждого GaugePopover (pop.info),
    // чтобы исходящий поповер не перерисовывался чужим kind при кросс-фейде.

    // Поповер шкалы (Q7): компактная пилюля у своего пробега. active
    // управляет opacity и слайдом; скрытие — обратный слайд + fade FADE_MS.
    component GaugePopover: Rectangle {
        id: pop

        property bool active: false
        // Снапшот kind на момент активации: без него исходящий поповер
        // мгновенно перерисовался бы чужой иконкой/баром во время 200ms
        // фейда при кросс-стороннем переключении (T18 review P2).
        property string kind: ""
        onActiveChanged: if (active) kind = root.kind
        readonly property var info: OsdLogic.display(kind, {
            volume: Audio.value,
            muted: Audio.muted,
            micValue: Audio.micValue,
            micMuted: Audio.micMuted,
            brightness: Backlight.value
        })
        readonly property color accentColor: info ? Theme[info.accent] : Theme.neon

        implicitWidth: popRow.width + 2 * 12
        implicitHeight: 34
        radius: Theme.radius
        color: Theme.ink
        border.color: Theme.hairline
        border.width: 1

        opacity: active ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: pop.active ? OsdLogic.SHOW_MS : OsdLogic.FADE_MS
                easing.type: Easing.OutCubic
            }
        }
        // Слайд из угла островка (task 19.1 D): slide 0 → пилюля стоит в
        // углу (slideFrom*, точка приходит снаружи — левый/правый угол низа
        // островка), 1 → позиция покоя. Один Behavior на оба направления:
        // SHOW_MS OutCubic при появлении, FADE_MS при скрытии.
        property real slideFromX: 0
        property real slideFromY: 0
        property real slide: active ? 1 : 0
        Behavior on slide {
            NumberAnimation {
                duration: pop.active ? OsdLogic.SHOW_MS : OsdLogic.FADE_MS
                easing.type: Easing.OutCubic
            }
        }
        transform: Translate {
            x: pop.slideFromX * (1 - pop.slide)
            y: pop.slideFromY * (1 - pop.slide)
        }
        visible: opacity > 0.01
        y: 0

        Row {
            id: popRow

            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: 12
            spacing: 10

            MaterialIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: pop.info ? pop.info.icon : ""
                pixelSize: 18
                color: Theme.paper
            }

            // Тонкий бар 90×3 (Q7: компактнее прежних 120): трек hairline,
            // заполнение — цвет шкалы рамки. mic — без бара (OsdLogic.hasBar).
            Item {
                width: 90
                height: 3

                anchors.verticalCenter: parent.verticalCenter
                visible: OsdLogic.hasBar(pop.kind)

                Rectangle {
                    anchors.fill: parent
                    radius: 1.5
                    color: Theme.hairline
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 90 * (pop.info ? pop.info.value : 0)
                    height: 3
                    radius: 1.5
                    color: pop.accentColor
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: OsdLogic.text(pop.kind, {
                    volume: Audio.value,
                    muted: Audio.muted,
                    micValue: Audio.micValue,
                    micMuted: Audio.micMuted,
                    brightness: Backlight.value
                })
                color: Theme.paper
                font.family: Theme.displayFont
                font.weight: Theme.fontNumberWeight
                font.pixelSize: 13
            }
        }
    }

    // Левый (яркость): x ≈ угол шкалы (fw+R от кромки), y = 0. Старт слайда —
    // левый угол низа островка (width/2 − islandWidth/2). Правый
    // (громкость/мик) — зеркально; его позиция покоя от правой кромки,
    // поэтому restX выражен через width самого поповера.
    GaugePopover {
        id: leftPop

        x: Theme.frameWidth + Theme.radius
        active: root.shown && root.activeSide === "left"
        slideFromX: root.islandWidth > 0
            ? root.width / 2 - root.islandWidth / 2 - x : 0
        slideFromY: root.islandHeight > 0
            ? root.islandHeight - root.margins.top : 0
    }

    GaugePopover {
        id: rightPop

        anchors.right: parent.right
        anchors.rightMargin: Theme.frameWidth + Theme.radius
        active: root.shown && root.activeSide === "right"
        slideFromX: root.islandWidth > 0
            ? root.width / 2 + root.islandWidth / 2
                - (root.width - Theme.frameWidth - Theme.radius - width) : 0
        slideFromY: root.islandHeight > 0
            ? root.islandHeight - root.margins.top : 0
    }
}
