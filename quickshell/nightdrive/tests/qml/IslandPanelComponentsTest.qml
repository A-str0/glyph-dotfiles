import QtQuick
import QtTest

TestCase {
    name: "IslandPanelComponents"
    when: windowShown

    function loadComponent(fileName) {
        return Qt.createComponent(
            Qt.resolvedUrl("../../bar/" + fileName), Component.PreferSynchronous)
    }

    function test_statusRowFormatsTimeAndResources() {
        const component = loadComponent("StatusRow.qml")
        verify(component.status === Component.Ready, component.errorString())

        const row = component.createObject(this, {
            clockDate: new Date(2026, 11, 5, 17, 42, 0),
            cpuPercent: 12.6,
            ramPercent: 61.4,
        })
        verify(row !== null, component.errorString())

        compare(findChild(row, "timeLabel").text, "17:42")
        compare(findChild(row, "cpuLabel").text, "CPU 13%")
        compare(findChild(row, "ramLabel").text, "RAM 61%")

        row.cpuPercent = 0
        compare(findChild(row, "cpuLabel").text, "CPU 0%")
        row.destroy()
    }

    function test_notificationPreviewRendersContentAndCriticalState() {
        const component = loadComponent("NotificationPreview.qml")
        verify(component.status === Component.Ready, component.errorString())

        const preview = component.createObject(null, {
            notification: {
                id: 42,
                appName: "Player",
                summary: "Track ended",
                body: "first line\nsecond line",
                critical: true,
                closed: false,
            },
        })
        verify(preview !== null, component.errorString())
        compare(preview.visible, true)

        compare(findChild(preview, "appLabel").text, "Player")
        compare(findChild(preview, "summaryLabel").text, "Track ended")
        compare(findChild(preview, "bodyLabel").text, "first line second line")
        compare(findChild(preview, "criticalMarker").visible, true)

        preview.notification = {
            id: 42,
            appName: "Player",
            summary: "Track ended",
            body: "first line\nsecond line",
            critical: false,
            closed: false,
        }
        verify(!findChild(preview, "criticalMarker").visible)
        preview.destroy()
    }
}
