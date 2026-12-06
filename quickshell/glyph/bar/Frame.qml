import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import Qt5Compat.GraphicalEffects

import "../theme" 1.0
import "../services" 1.0
import "../logic/edgescroll.js" as EdgeScroll

// Рамка вокруг всего экрана: видна всегда, клики проходят сквозь неё.
// По одному экземпляру на каждый экран создаёт shell.qml через Variants.
PanelWindow {
    id: root

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    // Рамка не должна резервировать место — niri уже оставляет gaps 16.
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "glyph-frame"
    // OnDemand: клик по рамке фокусирует слой — без этого Qt не создаёт
    // grabbing-popup для трей-меню ("parent window has received input").
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    color: "transparent"

    // Маска ввода: кликабелен островок + Г-пробеги шкал целиком (Q7 —
    // скролл/ховер над всей шкалой; три прямоугольника по сегментам на
    // шкалу, заменяют strips 8px и 24×160); всё остальное — сквозь.
    // Region { item: ... } отслеживает геометрию целей в реальном времени,
    // поэтому маска следует за свёрнутым/раскрытым/скрытым состоянием (Review Focus 1).
    // Дочерние Region объединяются с основным (default Intersection.Combine).
    mask: Region {
        item: islandHitArea
        radius: Theme.radius

        Region { item: gaugeLeft.zoneTopItem }
        Region { item: gaugeLeft.zoneCornerItem }
        Region { item: gaugeLeft.zoneSideItem }
        Region { item: gaugeRight.zoneTopItem }
        Region { item: gaugeRight.zoneCornerItem }
        Region { item: gaugeRight.zoneSideItem }
        Region { item: powerGlyph.hitItem }
    }

    // Виньетка затемнения обоев: радиальное затемнение к краям, живёт в
    // слое рамки (Top) — включается вместе с wallpaper-dim (ipc vignette),
    // гаснет на пустом рабочем столе. Гаусс-спад smoothstep, сила 0.5.
    property bool vignetteDim: false
    // Истина только для экрана, на котором Launcher получил клавиатурный фокус.
    property bool launcherActive: false

    RadialGradient {
        anchors.fill: parent
        opacity: root.vignetteDim ? 1 : 0
        Behavior on opacity {
            NumberAnimation { duration: 260; easing.type: Easing.OutQuad }
        }

        // Эллипс по экрану с запасом ×1.15: середины кромок ~0.85 позиции,
        // углы зажимаются на последнем стопе (0.35) — мягкая виньетка,
        // не давящая к чёрному поверх затемнения и теней рамки.
        horizontalRadius: width * 0.0 * 1.15
        verticalRadius: height * 0.5 * 1.15
        gradient: Gradient {
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: 0.62; color: "transparent" }
            GradientStop { position: 0.85; color: Qt.rgba(0, 0, 0, 0.16) }
            GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.35) }
        }
    }

    // Скрытие рамки: fade при maximize-to-edges на сфокусированном окне.
    // QsWindow не имеет opacity — анимируем contentItem (реальный QQuickItem окна).
    readonly property bool hidden: Niri.frameHidden(screen ? screen.name : "")
    contentItem.opacity: hidden ? 0 : 1
    // D6/T15: fade сознательно НЕ пружина — пружинная анимация оседает с
    // остаточным отклонением и может не дойти ровно до 0, а гейт
    // visible: contentItem.opacity > 0 тогда оставил бы слой замапенным.
    Behavior on contentItem.opacity {
        NumberAnimation { duration: Theme.animMs }
    }
    // Прячем окно после завершения fade-out (contentItem.opacity == 0).
    visible: contentItem.opacity > 0

    // D2: ширина островка для fillets. Island — ребёнок Frame (не отдельное
    // окно), поэтому биндинг живой внутри Frame; прокидка из shell.qml из
    // брифа не нужна — Island инстансится здесь.
    readonly property real islandWidth: island.width

    // Высота островка для OSD-слайда (task 19.1 D): угол низа островка —
    // стартовая точка поповеров; shell.qml прокидывает её в Osd-делегаты.
    readonly property real islandHeight: island.height

    // The launcher uses the same live hit rectangle as the frame input mask,
    // independent of the battery track's visual layout.
    readonly property var batteryHitGeometry: ({
        x: powerGlyph.x + powerGlyph.hitItem.x,
        y: powerGlyph.y + powerGlyph.hitItem.y,
        width: powerGlyph.hitItem.width,
        height: powerGlyph.hitItem.height,
    })

    // Радиус вогнутых fillets стыка ленты и боков островка. Спека Q7 хотела
    // r=28 (стенд предполагал высоту пилюли ~34px); в коде фактически 25px
    // (frameWidth 7 + 18) при радиусе углов пилюли 12 — вертикальный борт
    // fillet (y до fw+r) высунулся бы из-под скруглённого угла пилюли: край
    // пилюли отходит от x=+2 уже на y≈19.6. Max целый feasible: r=12 (низ
    // борта y=19, запас 0.6px; r=13 уже даёт выступ 0.4px за край пилюли,
    // а не зазор) — task-18-report.
    // Q9 — динамический r: collapsed 12 (тот же потолок), expanded 28
    // (выбор юзера — слайдер). Feasibility 28 при высоте разворота 110:
    // край островка отходит от x=+2 на y≈104.6, борт fillet кончается на
    // y = frameWidth + r = 35 — запас ≈ 69.6px. Переход (островок морфится
    // Behavior'ом 150ms OutQuad — Island.qml): оба биндинга едут вместе,
    // интерполированный r всегда ≤ 28, margin не падает ниже свёрнутых
    // 0.6px. НЕ Spring — оседает с остаточным отклонением (D6/T15).
    // (Behavior пишет интерполированное значение — свойство не readonly.)
    property real filletR: island.expanded ? 28 : 12
    Behavior on filletR {
        NumberAnimation { duration: 150; easing.type: Easing.OutQuad }
    }
    // Границы боков островка в координатах frameShape (островок по центру).
    readonly property real islandLeft: frameShape.width / 2 - islandWidth / 2
    readonly property real islandRight: frameShape.width / 2 + islandWidth / 2

    // Тень ЛЕНТ РАМКИ: RectangularShadow = геометрия ленты (margin 0,
    // offset 0 — сдвиг оставлял щель сверху и рвал стык с лентой). ВНИЗ ПО
    // Z: тень объявлена ДО frameShape — заливка тени перекрывается лентой,
    // наружу торчит только мягкий ореол внутрь экрана (blur ±30px).
    RectangularShadow { // left
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: Theme.frameWidth
        radius: Theme.radius
        blur: 30
        spread: 1
        offset: Qt.vector2d(0, 0)
        color: Qt.rgba(0, 0, 0, 1.0)
    }
    RectangularShadow { // right
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: Theme.frameWidth
        radius: Theme.radius
        blur: 30
	spread: 1
        offset: Qt.vector2d(0, 0)
        color: Qt.rgba(0, 0, 0, 1.0)
    }
    RectangularShadow { // up
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: Theme.frameWidth
        radius: Theme.radius
        blur: 30
        spread: 1
        offset: Qt.vector2d(0, 0)
        color: Qt.rgba(0, 0, 0, 1.0)
    }
    RectangularShadow { // down
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Theme.frameWidth
        radius: Theme.radius
        blur: 30
        spread: 1
        offset: Qt.vector2d(0, 0)
        color: Qt.rgba(0, 0, 0, 1.0)
    }

    Shape {
        id: frameShape
        anchors.fill: parent

        ShapePath {
            fillColor: Theme.ink
            strokeColor: "transparent"
            // OddEvenFill: внутренний скруглённый прямоугольник «вычитается» из внешнего.
            fillRule: ShapePath.OddEvenFill

            // Внешний контур — весь экран, внешние углы уходят за край.
            PathMove { x: 0; y: 0 }
            PathLine { x: frameShape.width; y: 0 }
            PathLine { x: frameShape.width; y: frameShape.height }
            PathLine { x: 0; y: frameShape.height }
            PathLine { x: 0; y: 0 }

            // Внутренний контур — отступ на толщину рамки, внутренние углы радиусом 12.
            // PathArc (не PathRectangle): последний есть только в Qt >= 6.8, у quickshell минимум 6.6.
            PathMove { x: Theme.frameWidth + Theme.radius; y: Theme.frameWidth }
            PathLine {
                x: frameShape.width - Theme.frameWidth - Theme.radius
                y: Theme.frameWidth
            }
            PathArc {
                x: frameShape.width - Theme.frameWidth
                y: Theme.frameWidth + Theme.radius
                radiusX: Theme.radius
                radiusY: Theme.radius
                useLargeArc: false
                direction: PathArc.Clockwise
            }
            PathLine {
                x: frameShape.width - Theme.frameWidth
                y: frameShape.height - Theme.frameWidth - Theme.radius
            }
            PathArc {
                x: frameShape.width - Theme.frameWidth - Theme.radius
                y: frameShape.height - Theme.frameWidth
                radiusX: Theme.radius
                radiusY: Theme.radius
                useLargeArc: false
                direction: PathArc.Clockwise
            }
            PathLine {
                x: Theme.frameWidth + Theme.radius
                y: frameShape.height - Theme.frameWidth
            }
            PathArc {
                x: Theme.frameWidth
                y: frameShape.height - Theme.frameWidth - Theme.radius
                radiusX: Theme.radius
                radiusY: Theme.radius
                useLargeArc: false
                direction: PathArc.Clockwise
            }
            PathLine {
                x: Theme.frameWidth
                y: Theme.frameWidth + Theme.radius
            }
            PathArc {
                x: Theme.frameWidth + Theme.radius
                y: Theme.frameWidth
                radiusX: Theme.radius
                radiusY: Theme.radius
                useLargeArc: false
                direction: PathArc.Clockwise
            }
        }

        // D2: вогнутые fillets — стык внутренней кромки верхней ленты и боков
        // островка, силуэт «лента + островок» без щели (кратчайшая дуга,
        // прижатая к углу стыка). Верх/борт перекрывают соседей на 1–2px —
        // задел против antialiasing-шва по общей кромке двух заливок;
        // боковая часть уходит под непрозрачный фон островка.
        ShapePath {
            fillColor: Theme.ink
            strokeColor: "transparent"

            // Левый fillet: по верхней кромке к островку, вниз под него,
            // дуга обратно к началу (Counterclockwise в экранных осях).
            PathMove { x: root.islandLeft - root.filletR; y: Theme.frameWidth - 1 }
            PathLine { x: root.islandLeft + 2; y: Theme.frameWidth - 1 }
            PathLine { x: root.islandLeft + 2; y: Theme.frameWidth + root.filletR }
            PathArc {
                x: root.islandLeft - root.filletR
                y: Theme.frameWidth - 1
                radiusX: root.filletR
                radiusY: root.filletR
                useLargeArc: false
                direction: PathArc.Counterclockwise
            }

            // Правый fillet — зеркально (дуга по часовой).
            PathMove { x: root.islandRight + root.filletR; y: Theme.frameWidth - 1 }
            PathLine { x: root.islandRight - 2; y: Theme.frameWidth - 1 }
            PathLine { x: root.islandRight - 2; y: Theme.frameWidth + root.filletR }
            PathArc {
                x: root.islandRight + root.filletR
                y: Theme.frameWidth - 1
                radiusX: root.filletR
                radiusY: root.filletR
                useLargeArc: false
                direction: PathArc.Clockwise
            }
        }

        // E3 (task 19.1): внутренняя 1px обводка по контуру рамки — глубина
        // бара: полупрозрачная чёрная линия на внутренней кромке читается
        // как тень перехода лента→экран. Тот же внутренний контур, что у
        // вычитания выше, но без заливки; штрих 1px сидит на кромке (пол-
        // пикселя на ленте, пол- на экране) — мягкая граница без нового
        // силуэта.
        ShapePath {
            fillColor: "transparent"
            strokeColor: Qt.alpha("#000000", 0.35)
            strokeWidth: 1

            PathMove { x: Theme.frameWidth + Theme.radius; y: Theme.frameWidth }
            PathLine {
                x: frameShape.width - Theme.frameWidth - Theme.radius
                y: Theme.frameWidth
            }
            PathArc {
                x: frameShape.width - Theme.frameWidth
                y: Theme.frameWidth + Theme.radius
                radiusX: Theme.radius
                radiusY: Theme.radius
                useLargeArc: false
                direction: PathArc.Clockwise
            }
            PathLine {
                x: frameShape.width - Theme.frameWidth
                y: frameShape.height - Theme.frameWidth - Theme.radius
            }
            PathArc {
                x: frameShape.width - Theme.frameWidth - Theme.radius
                y: frameShape.height - Theme.frameWidth
                radiusX: Theme.radius
                radiusY: Theme.radius
                useLargeArc: false
                direction: PathArc.Clockwise
            }
            PathLine {
                x: Theme.frameWidth + Theme.radius
                y: frameShape.height - Theme.frameWidth
            }
            PathArc {
                x: Theme.frameWidth
                y: frameShape.height - Theme.frameWidth - Theme.radius
                radiusX: Theme.radius
                radiusY: Theme.radius
                useLargeArc: false
                direction: PathArc.Clockwise
            }
            PathLine {
                x: Theme.frameWidth
                y: Theme.frameWidth + Theme.radius
            }
            PathArc {
                x: Theme.frameWidth + Theme.radius
                y: Theme.frameWidth
                radiusX: Theme.radius
                radiusY: Theme.radius
                useLargeArc: false
                direction: PathArc.Clockwise
            }
        }
    }

    PowerGlyph {
        id: powerGlyph
        width: parent.width
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        frameHidden: root.hidden
    }

    // D1 v2: шкалы — сама лента рамки: левый пробег = яркость (plasma),
    // правый зеркально = громкость (neon); дети Frame — наследуют его
    // opacity и скрываются вместе с рамкой.
    FrameGauge {
        id: gaugeLeft
        anchors.fill: parent
        side: "left"
        value: Backlight.value
        frameHidden: root.hidden
        fillColor: Theme.plasma
        onWheelScrolled: deltaY => root.gaugeWheel(leftStepper, brightnessBump, "left", deltaY)
    }

    FrameGauge {
        id: gaugeRight
        anchors.fill: parent
        side: "right"
        value: Audio.value
        muted: Audio.muted
        frameHidden: root.hidden
        fillColor: Theme.neon
        onWheelScrolled: deltaY => root.gaugeWheel(rightStepper, volumeBump, "right", deltaY)
    }

    Connections {
        target: Hud
        function onOsdSignal(kind) {
            if (root.hidden) return;
            if (kind === "brightness") gaugeLeft.reveal();
            else if (kind === "volume" || kind === "mute") gaugeRight.reveal();
        }
    }

    // Q7: шаг колеса со шкалы. Направление natural (Theme.gaugeScrollInverted
    // = false): колесо вверх = больше — как было у strips; флип — одна константа.
    // Аргументы — как раньше у strips: свой stepper (трекпад копит дельты до
    // шага) и свой Process.
    function gaugeWheel(stepper, proc, zone, deltaY) {
        const steps = stepper(deltaY);
        if (steps === 0) return;
        const dir = EdgeScroll.direction(steps, Theme.gaugeScrollInverted);
        if (dir === 0) return;
        root.bump(proc, EdgeScroll.command(zone, dir));
    }

    // Аккумуляторы дельт колеса (трекпад: мелкие события копятся до шага).
    property var leftStepper: EdgeScroll.createStepper()
    property var rightStepper: EdgeScroll.createStepper()

    // Запуск одноразовой команды: null-argv или занятый процесс — no-op
    // (паттерн services/Net.qml: пустой command никогда не запускается).
    function bump(proc, argv) {
        if (argv === null || proc.running) return;
        proc.command = argv;
        proc.running = true;
    }

    Process {
        id: brightnessBump
        command: []
        stdout: StdioCollector {}

        // Q6: шаг применён — немедленный refresh (Backlight.refresh) через
        // silent-надж, шкала меняется в кадре; OSD не открываем (полоса крутится
        // каждым щелчком колеса — пилюля моргала бы на каждый %).
        onExited: Hud.nudge("brightness", { silent: true })
    }

    Process {
        id: volumeBump
        command: []
        stdout: StdioCollector {}

        onExited: Hud.nudge("volume", { silent: true })
    }

    // Тень островка на обои/окна (niri тени layer-shell не рисует —
    // рисуем сами). RectangularShadow (Qt 6.9+) — тень от скруглённого
    // прямоугольника: blur распирает тень за границы item, поэтому
    // margins -44 дают запас (blur 30 + offset 12 = 42 снизу).
    RectangularShadow {
        anchors.fill: island
        radius: Theme.radius
        blur: 30
        spread: 0
        offset: Qt.vector2d(0, 12)
        color: Qt.rgba(0, 0, 0, 0.85)
    }

    // Островок: свёрнутая пилюля, ховером раскрывается в панель.
    Island {
        id: island
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        launcherActive: root.launcherActive
    }

    // Невидимая hit-зона, повторяющая геометрию островка — её читает mask выше.
    Item {
        id: islandHitArea
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: hidden ? 0 : island.width
        height: hidden ? 0 : island.height
    }
}
