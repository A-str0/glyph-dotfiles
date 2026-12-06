import QtQuick
import Quickshell.Services.UPower
import Quickshell.Io

import "../theme" 1.0

Item {
    id: root
    property bool frameHidden: false
    property real centerGap: 20
    readonly property var battery: UPower.displayDevice
    readonly property bool available: battery !== null && battery.isPresent && battery.isLaptopBattery
    readonly property bool hovered: available && hit.containsMouse && !frameHidden
    readonly property bool plugged: !UPower.onBattery
    readonly property bool charging: available && battery.state === UPowerDeviceState.Charging
    readonly property real charge: available ? Math.max(0, Math.min(1, battery.percentage)) : 0
    readonly property color litColor: charge < 0.2 && !plugged ? Theme.blood : Theme.neon
    readonly property alias hitItem: hit
    readonly property real nominalTrackWidth: 216
    readonly property real trackWidth: Math.min(nominalTrackWidth,
        Math.max(0, width - Math.max(0, centerGap) - 24))

    height: Theme.frameWidth
    visible: available

    property real pulse: 0
    property bool ready: false
    Component.onCompleted: ready = true
    onPluggedChanged: if (ready && plugged && available && !frameHidden) chargePulse.restart()

    NumberAnimation {
        id: chargePulse
        target: root
        property: "pulse"
        from: 0; to: 1
        duration: 1150
    }

    Rectangle {
        id: track
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        width: root.trackWidth
        height: 2
        radius: height / 2
        color: Qt.rgba(Theme.steel.r, Theme.steel.g, Theme.steel.b, 0.5)

        Rectangle {
            id: fill
            x: 0
            width: track.width * root.charge
            height: track.height
            radius: track.radius
            color: root.litColor
            opacity: root.hovered ? 1 : 0.78 + 0.22 * root.wake
        }
    }

    function ramp(start, end, phase) {
        const t = Math.max(0, Math.min(1, (phase - start) / (end - start)));
        return t * t * (3 - 2 * t);
    }

    readonly property real wake: ramp(0, 0.18, pulse) * (1 - ramp(0.26, 0.76, pulse))
    readonly property color pulseGreen: "#8af5b2"

    // A single soft path connects the bottom and both sides without seams.
    ShaderEffect {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 108
        visible: chargePulse.running && !root.frameHidden
        opacity: root.ramp(0, 0.18, root.pulse) * (1 - root.ramp(0.59, 1, root.pulse)) * 0.72
        property real waveWidth: width
        property real waveHeight: height
        property real frameWidth: Theme.frameWidth
        property real spread: root.ramp(0.05, 0.52, root.pulse)
        property real rise: root.ramp(0.43, 0.75, root.pulse)
        property color tint: root.pulseGreen
        fragmentShader: "charge-wave.frag.qsb"
    }

    // Quickshell's UPower wrapper exposes estimates but not EnergyRate.
    // Query the same display device only while the details are open.
    property real watts: -1
    onHoveredChanged: {
        if (hovered && !rate.running) rate.running = true;
    }
    Timer {
        interval: 2500
        running: root.hovered
        repeat: true
        onTriggered: if (!rate.running) rate.running = true
    }
    Process {
        id: rate
        command: ["busctl", "--system", "get-property", "org.freedesktop.UPower",
            "/org/freedesktop/UPower/devices/DisplayDevice", "org.freedesktop.UPower.Device", "EnergyRate"]
        stdout: StdioCollector {}
        onExited: (code, status) => {
            const match = stdout.text.trim().match(/^d\s+(\S+)$/);
            const value = code === 0 && match ? Number(match[1]) : -1;
            root.watts = Number.isFinite(value) && value >= 0 ? value : -1;
        }
    }

    function estimate(seconds) {
        if (seconds <= 0) return "нет оценки";
        const minutes = Math.max(1, Math.round(seconds / 60));
        return minutes >= 60 ? Math.floor(minutes / 60) + " ч " + minutes % 60 + " мин" : minutes + " мин";
    }

    readonly property string details: {
        if (!available) return "";
        const time = charging ? "до полного: " + estimate(battery.timeToFull)
            : plugged ? "от сети" : "осталось: " + estimate(battery.timeToEmpty);
        const rateText = watts >= 0 && (watts > 0 || (plugged && !charging))
            ? watts.toFixed(1) + " Вт" : "— Вт";
        return time + " · " + rateText;
    }

    FrameDrop {
        z: -1
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.top
        anchors.bottomMargin: -1
        growsUp: true
        shown: root.hovered
        accent: root.litColor
        text: Math.round(root.charge * 100) + "%" + (root.charging
            ? " · заряжается" : root.plugged ? " · от сети" : " · от батареи") + "\n" + root.details
    }

    MouseArea {
        id: hit
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.available && !root.frameHidden ? root.trackWidth : 0
        height: width > 0 ? parent.height : 0
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        onWheel: wheel => wheel.accepted = false
    }
}
