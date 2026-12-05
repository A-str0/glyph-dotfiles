pragma Singleton

import Quickshell.Io
import QtQuick

// Яркость подсветки для шкалы на рамке (bar/FrameGauge.qml): доля
// brightness/max_brightness из sysfs amdgpu_bl1, [0..1], 0 до первого чтения.
// sysfs-файлы не шлют inotify-события (проверено 2026-11-30: watchChanges
// не срабатывает на brightnessctl) — поллим reload() раз в секунду,
// как в SysInfo.qml для /proc: reload асинхронный, text() читается в onLoaded.
// Item, а не QtObject: синглтону нужны дети-объекты (FileView) —
// на этом падает компиляция синглтона (см. SysInfo.qml).
Item {
    id: root

    // Заполнение шкалы яркости, [0..1].
    property real value: 0

    property int brightness: 0
    property int maxBrightness: 0

    onBrightnessChanged: root.recompute()
    onMaxBrightnessChanged: root.recompute()

    function recompute() {
        if (root.maxBrightness <= 0) return;
        root.value = Math.min(1, Math.max(0, root.brightness / root.maxBrightness));
    }

    FileView {
        id: brightnessFile
        path: "/sys/class/backlight/amdgpu_bl1/brightness"
        onLoaded: root.brightness = parseInt(brightnessFile.text(), 10) || 0
    }

    FileView {
        id: maxBrightnessFile
        path: "/sys/class/backlight/amdgpu_bl1/max_brightness"
        onLoaded: root.maxBrightness = parseInt(maxBrightnessFile.text(), 10) || 0
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    // Q6: немедленное чтение sysfs вместо ожидания поллинга — вызывает
    // Hud.nudge("brightness", …) (XF86-цепочка в binds.kdl, edge-scroll).
    function refresh() {
        brightnessFile.reload();
        maxBrightnessFile.reload();
    }
}
