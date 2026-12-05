import QtQuick
import QtQuick.Shapes

import "../theme" 1.0
import "../logic/framepath.js" as FramePath

// Шкала НА РАМКЕ (delta D1, refinement 2026-12-01: «не должно заполнять
// всю ширину рамки», L-пробег 3:2). ТОНКИЙ штрих ≈3px по средней линии
// ленты — ink рамки виден с обеих сторон зажжённой линии. Пробег — L
// вокруг верхнего угла (геометрия в logic/framepath.js): верхний сегмент
// T + угловая дуга + боковой S, длины S = 0.10·h, T = 1.5·S (Q7).
// Заполнение — от дальнего конца верхнего сегмента (точка ближе к центру
// экрана) к углу и вниз по боку. Левый пробег = яркость (plasma), правый
// зеркально = громкость (neon). Незажжённая часть — обычная ink-рамка;
// бледная сталь @ 0.25 (mute — blood @ 0.25) той же ширины 3px размечает
// протяжённость пробега. Изменение value зажигает свечение — широкий
// штрих (3+6) вдоль ЗАЖЖЁННОГО сегмента, NumberAnimation гасит за 600ms.
// Hover/скролл-зона = весь Г-пробег (Q7): три прямоугольника по сегментам
// геометрии — колесо меняет значение (signal наверх, Frame.qml крутит bump
// с инверсией Theme.gaugeScrollInverted), ховер показывает подпись %.
Item {
    id: root

    // Сторона рамки: "left" (яркость) | "right" (громкость); геометрия в
    // logic/framepath.js — та же параметризация, что рисует Frame.qml.
    property string side: "left"
    // Значение [0..1]: Backlight.value / Audio.value.
    property real value: 0
    // Mute: заполнение прижато к нулю, разметка blood.
    property bool muted: false
    // Цвет заполнения: яркость — plasma, звук — neon (спека D1).
    property color fillColor: Theme.plasma
    // Рамка скрыта (maximize-to-edges): hover-зоны сворачиваются, чтобы
    // не поглощать ввод поверх развёрнутого окна.
    property bool frameHidden: false

    // Q7: колесо над пробегом — дельта наверх (Frame.qml: stepper →
    // direction(Theme.gaugeScrollInverted) → bump той же стороны).
    signal wheelScrolled(real deltaY)

    // Средняя линия ленты для стороны (null на неизвестном side — Shape гасится).
    readonly property var run: FramePath.runGeometry(width, height, Theme.frameWidth, Theme.radius, root.side)
    // Части заполнения (всегда 3 слота line/arc/line; неактивные вырождены
    // в начальную точку) — их конечные точки читают штрихи ниже.
    readonly property var parts: root.run ? FramePath.fillParts(root.run, root.fillValue) : []

    // Штрих шкалы ТОНЬШЕ ленты (спека refinement: ≈3px по средней линии,
    // НЕ Theme.frameWidth) — ink рамки остается виден по обе стороны линии.
    readonly property real strokeWidth: 3
    readonly property real glowWidth: root.strokeWidth + 6
    // Есть хоть что-то зажжённое (нулевой контур с RoundCap не должен
    // оставлять точку-артефакт).
    readonly property bool lit: root.fillValue * (root.run ? root.run.length : 0) > 0

    // Показанное заполнение: mute прижимает к нулю. Q6: короткий ease 120ms
    // (раунд-2 «gauge-fast») — не старая пружина 600ms («тягучесть» отклонена)
    // и не голое присвоение после T16 («щелкает» без анимации). Вспышка
    // свечения при изменении сохранена (glowAnim).
    property real fillValue: root.muted ? 0 : Math.min(1, Math.max(0, root.value))
    Behavior on fillValue {
        NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
    }

    // Альфа свечения; первый биндинг value при старте не вспыхивает
    // (guard _ready: до Component.onCompleted анимацию не запускаем).
    property real glow: 0
    property bool _ready: false
    Component.onCompleted: root._ready = true

    onValueChanged: {
        if (!root._ready) return;
        glowAnim.restart();
    }

    NumberAnimation {
        id: glowAnim
        target: root
        property: "glow"
        from: 0.5
        to: 0
        duration: 600
    }

    Shape {
        anchors.fill: parent
        enabled: root.run !== null

        // Разметка протяжённости пробега: полный L-контур (верх → дуга →
        // бок), сталь @ 0.25 (mute — blood @ 0.25), ширина как у заполнения.
        ShapePath {
            strokeColor: root.muted
                ? Qt.rgba(Theme.blood.r, Theme.blood.g, Theme.blood.b, 0.25)
                : Qt.rgba(Theme.steel.r, Theme.steel.g, Theme.steel.b, 0.25)
            strokeWidth: root.strokeWidth
            capStyle: ShapePath.RoundCap
            fillColor: "transparent"

            PathMove { x: root.run.start.x; y: root.run.start.y }
// Направление дуги задаётся флагом cw из geometry (рост угла —
// по часовой, убывание — против): неверный флаг разворачивает дугу
// зеркально вокруг чужого центра — поймано на живом скриншоте.

            PathLine { x: root.run.segments[0].x; y: root.run.segments[0].y }
            PathArc {
                x: root.run.segments[1].x; y: root.run.segments[1].y
                radiusX: root.run.segments[1].r; radiusY: root.run.segments[1].r
                useLargeArc: false
                direction: root.run.segments[1].cw ? PathArc.Clockwise : PathArc.Counterclockwise
            }
            PathLine { x: root.run.segments[2].x; y: root.run.segments[2].y }
        }

        // Свечение — вдоль зажжённого сегмента (спека D1 v2), тот же контур:
        // широкая альфа-обводка, гаснет за 600ms (glow → 0 — невидим между
        // вспышками). Три подконтура по частям заполнения.
        ShapePath {
            strokeColor: Qt.rgba(root.fillColor.r, root.fillColor.g, root.fillColor.b, root.glow)
            strokeWidth: root.parts[0].active && root.lit ? root.glowWidth : 0
            capStyle: ShapePath.RoundCap
            fillColor: "transparent"

            PathMove { x: root.parts[0].x0; y: root.parts[0].y0 }
            PathLine { x: root.parts[0].x; y: root.parts[0].y }
        }
        ShapePath {
            strokeColor: Qt.rgba(root.fillColor.r, root.fillColor.g, root.fillColor.b, root.glow)
            strokeWidth: root.parts[1].active && root.lit ? root.glowWidth : 0
            capStyle: ShapePath.RoundCap
            fillColor: "transparent"

            PathMove { x: root.parts[1].x0; y: root.parts[1].y0 }
            PathArc {
                x: root.parts[1].x; y: root.parts[1].y
                radiusX: root.parts[1].r; radiusY: root.parts[1].r
                useLargeArc: false
                direction: root.parts[1].cw ? PathArc.Clockwise : PathArc.Counterclockwise
            }
        }
        ShapePath {
            strokeColor: Qt.rgba(root.fillColor.r, root.fillColor.g, root.fillColor.b, root.glow)
            strokeWidth: root.parts[2].active && root.lit ? root.glowWidth : 0
            capStyle: ShapePath.RoundCap
            fillColor: "transparent"

            PathMove { x: root.parts[2].x0; y: root.parts[2].y0 }
            PathLine { x: root.parts[2].x; y: root.parts[2].y }
        }

        // Заполнение значения — непрозрачный fillColor, ширина 3px (та же
        // средняя линия, что и разметка выше).
        ShapePath {
            strokeColor: root.fillColor
            strokeWidth: root.parts[0].active && root.lit ? root.strokeWidth : 0
            capStyle: ShapePath.RoundCap
            fillColor: "transparent"

            PathMove { x: root.parts[0].x0; y: root.parts[0].y0 }
            PathLine { x: root.parts[0].x; y: root.parts[0].y }
        }
        ShapePath {
            strokeColor: root.fillColor
            strokeWidth: root.parts[1].active && root.lit ? root.strokeWidth : 0
            capStyle: ShapePath.RoundCap
            fillColor: "transparent"

            PathMove { x: root.parts[1].x0; y: root.parts[1].y0 }
            PathArc {
                x: root.parts[1].x; y: root.parts[1].y
                radiusX: root.parts[1].r; radiusY: root.parts[1].r
                useLargeArc: false
                direction: root.parts[1].cw ? PathArc.Clockwise : PathArc.Counterclockwise
            }
        }
        ShapePath {
            strokeColor: root.fillColor
            strokeWidth: root.parts[2].active && root.lit ? root.strokeWidth : 0
            capStyle: ShapePath.RoundCap
            fillColor: "transparent"

            PathMove { x: root.parts[2].x0; y: root.parts[2].y0 }
            PathLine { x: root.parts[2].x; y: root.parts[2].y }
        }
    }

    // Hover/скролл-зона = весь Г-пробег (Q7, замена strips 8px/24×160):
    // три прямоугольника по сегментам geometry — верхний T (лента y 0..fw),
    // угловой блок fw+R (внешняя половина — угол экрана, за ним ничего
    // нет) и боковой S (лента x 0..fw). Зоны схлопываются при frameHidden.
    // Кнопки не принимаем; wheel уходит signal'ом наверх.
    readonly property bool hovered: zoneTop.containsMouse || zoneCorner.containsMouse || zoneSide.containsMouse

    MouseArea {
        id: zoneTop
        // Верхний сегмент: лента y 0..fw, x от центра угла (fw+R) до дальнего
        // конца пробега (fw+R+T); левее добирает угловой блок.
        x: root.frameHidden || !root.run ? 0
            // Side-aware: у «left» cx совпадает с угловым концом, у «right»
            // cx = w−fw−R (1901) — зона уехала бы за экран. Берём экранную
            // координату углового конца пробега: segments[0].x0 (T18 review P1).
            : (root.side === "left" ? root.run.segments[1].cx : root.run.segments[0].x0)
        y: 0
        width: root.frameHidden || !root.run ? 0 : root.run.topLen
        height: root.frameHidden ? 0 : Theme.frameWidth
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        onWheel: wheel => root.wheelScrolled(wheel.angleDelta.y)
    }

    MouseArea {
        id: zoneCorner
        width: root.frameHidden ? 0 : Theme.frameWidth + Theme.radius
        height: root.frameHidden ? 0 : Theme.frameWidth + Theme.radius
        x: root.side === "left" ? 0 : root.width - width
        y: 0
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        onWheel: wheel => root.wheelScrolled(wheel.angleDelta.y)
    }

    MouseArea {
        id: zoneSide
        x: root.side === "left" ? 0 : root.width - Theme.frameWidth
        y: root.frameHidden ? 0 : Theme.frameWidth + Theme.radius
        width: root.frameHidden ? 0 : Theme.frameWidth
        height: root.frameHidden || !root.run ? 0 : root.run.sideLen
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        onWheel: wheel => root.wheelScrolled(wheel.angleDelta.y)
    }
    readonly property alias zoneTopItem: zoneTop
    readonly property alias zoneCornerItem: zoneCorner
    readonly property alias zoneSideItem: zoneSide

    function reveal() { dropTimer.restart(); }

    Timer { id: dropTimer; interval: 1500 }

    FrameDrop {
        z: -1 // The scale stays visible above the drop where their edges meet.
        shown: !root.frameHidden && (root.hovered || dropTimer.running)
        text: root.muted ? "mute" : Math.round(root.fillValue * 100) + "%"
        accent: root.muted ? Theme.blood : root.fillColor
        corner: root.side
        x: root.side === "left" ? 0 : root.width - width
    }
}
