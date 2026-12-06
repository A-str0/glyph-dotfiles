import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Shapes

import "../logic/launcher.js" as LauncherLogic
import "../services" 1.0
import "../theme" 1.0

PanelWindow {
    id: launcher

    property bool opened: false
    property real islandWidth: 0
    property real islandHeight: 0
    property var batteryHitGeometry: ({ x: 0, y: 0, width: 0, height: 0 })
    property bool displaySelectionResolved: false
    property bool displaysLauncher: false
    readonly property bool shouldDisplay: !displaySelectionResolved || displaysLauncher
    // Keep the island replaced until the Launcher fade-out is complete.
    readonly property bool presenting: opened || contentItem.opacity > 0
    // Явный выбор юзера (↓/клик) с момента последней смены запроса.
    // Авто-выделение первой строки (resetSelection) — НЕ выбор: без флага
    // Enter на arg-строках не выполняет (финальное ревью п.1).
    property bool explicitPick: false
    // T5: сеть, для которой открыто поле пароля ("" — полоски нет). Текст
    // ошибки iwctl показывается под полем, поле остаётся открытым.
    property string pendingWifiSsid: ""
    property string passwordError: ""
    signal openRequested()
    signal closeRequested()

    readonly property int boxPadding: 12
    readonly property int panelWidth: 314
    readonly property int rowHeight: 30
    readonly property int maxVisibleRows: 6
    readonly property int maxBoxHeight: Math.max(1, Math.min(Math.round(height * 0.6), height))

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    WlrLayershell.namespace: "glyph-launcher"

    color: "transparent"
    // Leave the frame's battery hover target out of the overlay's input region;
    // all remaining backdrop pixels still dismiss the launcher on click.
    mask: Region {
        item: backdrop
        Region {
            item: batteryPassThrough
            intersection: Intersection.Subtract
        }
    }
    contentItem.opacity: launcher.opened && launcher.shouldDisplay ? 1 : 0
    Behavior on contentItem.opacity {
        NumberAnimation { duration: Theme.animMs }
    }
    // Keep every surface mapped until focus selects one; then only the focused
    // screen remains visible. The outgoing selected surface stays for its fade.
    visible: (launcher.opened && launcher.shouldDisplay) || contentItem.opacity > 0

    onOpenedChanged: {
        if (opened) {
            if (searchInput.text !== RegistryHost.lastQuery) searchInput.text = RegistryHost.lastQuery;
            if (launcher.displaysLauncher) searchInput.forceActiveFocus();
        } else {
            // Закрытие лаунчера гасит незавершённый ввод пароля.
            launcher.pendingWifiSsid = "";
            launcher.passwordError = "";
            RegistryHost.cancelWifiPassword();
            // Выход из args-режима сбрасывает latch скана до следующего входа.
            if (RegistryHost.lastQuery !== "") RegistryHost.refresh("");
        }
    }

    function open(prefill: string) {
        if (!launcher.displaysLauncher) return;
        statusLine.text = "";
        statusTimer.stop();
        setQuery(prefill);
        openRequested();
        searchInput.forceActiveFocus();
    }

    function focusLauncherInput() {
        if (!launcher.opened) return;
        if (launcher.pendingWifiSsid !== "") passwordInput.forceActiveFocus();
        else searchInput.forceActiveFocus();
    }

    function setQuery(query: string) {
        if (searchInput.text === query) RegistryHost.refresh(query);
        else searchInput.text = query;
        searchInput.cursorPosition = searchInput.length;
        resetSelection();
    }

    function resetSelection() {
        explicitPick = false;
        results.currentIndex = results.count > 0 ? 0 : -1;
        results.positionViewAtBeginning();
    }

    function stepSelection(delta: int) {
        if (results.count === 0) return;
        explicitPick = true;
        results.currentIndex = Math.min(results.count - 1,
            Math.max(0, results.currentIndex + delta));
        results.positionViewAtIndex(results.currentIndex, ListView.Contain);
    }

    function selectedRow() {
        return LauncherLogic.selectedRow(results.currentItem);
    }

    function verbTakesArgs(verb: string): bool {
        // merged-реестр commands.toml: params-команда открывает варианты
        // только при явном args-списке (свободный хвост исполняется сразу).
        const item = (Commands.commands || []).find(i => i.verb === verb);
        if (!item) return false;
        if (item.params === true) return Array.isArray(item.args);
        return item.args === true || Array.isArray(item.args);
    }

    function activateRow(row) {
        if (!launcher.opened || !row) return;
        // args-глагол из списка команд открывает варианты, а не выполняется
        // и не записывается как использование. Команды живут за «/» — слэш
        // возвращается в запрос, иначе следующие строки будут приложениями.
        if (row.kind === "action" && verbTakesArgs(row.id)) {
            setQuery("/" + row.id + " ");
            return;
        }
        // Enter-policy (финальное ревью п.1): строки-варианты показаны сразу
        // после голого глагола и первая выделена автоматически; Enter до
        // явного выбора (↓/клик) — no-op без выполнения и без MRU-записи.
        // Tab завершает запрос (новая строка-действие) и выполняется как
        // раньше; kind "arg" возникает только при пустом argsText.
        if (row.kind === "arg" && !explicitPick) return;
        RegistryHost.activate(row);
    }

    // T5: отправка пароля из поля (Enter в passwordInput).
    function submitWifiPassword() {
        if (launcher.pendingWifiSsid === "") return;
        RegistryHost.connectWifiPassword(launcher.pendingWifiSsid, passwordInput.text);
    }

    function completeSelected() {
        const row = selectedRow();
        if (!row) return;
        const takesArgs = row.kind === "action" && typeof row.id === "string"
            && row.id.indexOf(":") === -1 && verbTakesArgs(row.id);
        const completion = LauncherLogic.completionForRow(row, takesArgs);
        if (completion !== null) setQuery(completion);
    }

    Connections {
        target: RegistryHost
        function onCloseRequested() { launcher.closeRequested(); }
        function onPasswordRequested(ssid) {
            if (!launcher.opened) return;
            launcher.pendingWifiSsid = ssid;
            launcher.passwordError = "";
            passwordInput.text = "";
            passwordInput.forceActiveFocus();
        }
        function onWifiPasswordError(ssid, message) {
            if (launcher.pendingWifiSsid !== ssid) return;
            launcher.passwordError = message;
            passwordInput.forceActiveFocus();
            passwordInput.selectAll();
        }
        function onWifiPasswordDone(ssid) {
            if (launcher.pendingWifiSsid !== ssid) return;
            launcher.pendingWifiSsid = "";
            launcher.passwordError = "";
            searchInput.forceActiveFocus();
        }
        function onStatusChanged(status) {
            if (!launcher.opened) return;
            statusLine.text = status;
            statusTimer.restart();
        }
        // RegistryHost.rows один на все экраны; строка ввода тоже должна
        // показывать тот запрос, для которого построены результаты.
        function onLastQueryChanged() {
            if (launcher.opened && searchInput.text !== RegistryHost.lastQuery) {
                searchInput.text = RegistryHost.lastQuery;
            }
        }
    }

    Timer {
        id: statusTimer

        interval: 4000
        onTriggered: statusLine.text = ""
    }

    Rectangle {
        id: backdrop

        anchors.fill: parent
        color: "transparent"

        MouseArea {
            anchors.fill: parent
            onClicked: launcher.closeRequested()
        }
    }

    Item {
        id: batteryPassThrough

        x: launcher.batteryHitGeometry.x
        y: launcher.batteryHitGeometry.y
        width: launcher.batteryHitGeometry.width
        height: launcher.batteryHitGeometry.height
    }

    Item {
        id: box

        anchors.horizontalCenter: parent.horizontalCenter
        y: 0
        width: Math.max(1, Math.min(launcher.panelWidth,
            launcher.width - 2 * launcher.boxPadding))
        height: searchHeader.height + body.height
        // Match the frame's concave top shoulders; only the results body clips.
        Shape {
            id: surface

            anchors.fill: parent
            readonly property real shoulder: Math.min(Theme.radius, height - rail)
            readonly property real corner: Math.min(Theme.radius, width / 2, (height - rail) / 2)
            readonly property real rail: Math.min(height, Theme.frameWidth - 1)

            ShapePath {
                fillColor: Theme.ink
                strokeColor: "transparent"
                startX: -surface.shoulder; startY: surface.rail
                PathLine { x: 0; y: 0 }
                PathLine { x: surface.width; y: 0 }
                PathLine { x: surface.width + surface.shoulder; y: surface.rail }
                PathQuad { x: surface.width; y: surface.rail + surface.shoulder; controlX: surface.width; controlY: surface.rail }
                PathLine { x: surface.width; y: surface.height - surface.corner }
                PathQuad { x: surface.width - surface.corner; y: surface.height; controlX: surface.width; controlY: surface.height }
                PathLine { x: surface.corner; y: surface.height }
                PathQuad { x: 0; y: surface.height - surface.corner; controlX: 0; controlY: surface.height }
                PathLine { x: 0; y: surface.rail + surface.shoulder }
                PathQuad { x: -surface.shoulder; y: surface.rail; controlX: 0; controlY: surface.rail }
            }
        }

        Item {
            id: searchHeader

            anchors.left: parent.left
            anchors.right: parent.right
            y: 0
            height: Math.max(1, launcher.islandHeight > 0
                ? launcher.islandHeight : Theme.frameWidth + 18)

            MouseArea {
                anchors.fill: parent
                onClicked: searchInput.forceActiveFocus()
            }

            TextInput {
                id: searchInput

                anchors.fill: parent
                anchors.leftMargin: launcher.boxPadding
                anchors.rightMargin: launcher.boxPadding + 32
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.paper
                font.pixelSize: 16
                font.family: Theme.displayFont
                clip: true
                cursorVisible: false

                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    visible: searchInput.text === ""
                    text: "> Поиск..."
                    color: Theme.steel
                    font: searchInput.font
                }

                onTextChanged: {
                    if (text !== RegistryHost.lastQuery) RegistryHost.refresh(text);
                    launcher.resetSelection();
                }

                Keys.priority: Keys.BeforeItem
                Keys.onEscapePressed: launcher.closeRequested()
                Keys.onReturnPressed: launcher.activateRow(launcher.selectedRow())
                Keys.onEnterPressed: launcher.activateRow(launcher.selectedRow())
                Keys.onUpPressed: launcher.stepSelection(-1)
                Keys.onDownPressed: launcher.stepSelection(1)
                Keys.onTabPressed: launcher.completeSelected()
            }

            Text {
                anchors.right: parent.right
                anchors.rightMargin: launcher.boxPadding
                anchors.verticalCenter: parent.verticalCenter
                text: "ESC"
                color: Theme.steel
                font.family: Theme.displayFont
                font.pixelSize: 11
            }
        }

        Item {
            id: body

            property real contentHeight: 2 * launcher.boxPadding + statusLine.height
                + separator.height + interactionHint.height + passwordRow.height
                + previewPanel.height + results.height + footerSeparator.height + footerHints.height
            anchors.top: searchHeader.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: launcher.opened
                ? Math.min(contentHeight, Math.max(0, launcher.maxBoxHeight - searchHeader.height)) : 0
            Behavior on height {
                NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutQuad }
            }
            clip: true

            MouseArea {
                anchors.fill: parent
                onClicked: searchInput.forceActiveFocus()
            }
        }

        Text {
            id: statusLine

            anchors.top: body.top
            anchors.topMargin: launcher.boxPadding
            anchors.left: body.left
            anchors.right: body.right
            anchors.leftMargin: launcher.boxPadding
            anchors.rightMargin: launcher.boxPadding
            height: text === "" ? 0 : 24
            visible: height > 0
            color: Theme.steel
            font.family: Theme.displayFont
            font.pixelSize: 12
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
        }

        Rectangle {
            id: separator

            anchors.top: statusLine.bottom
            anchors.left: statusLine.left
            anchors.right: statusLine.right
            height: 1
            color: Theme.hairline
        }

        Text {
            id: interactionHint

            anchors.top: separator.bottom
            anchors.left: statusLine.left
            anchors.right: statusLine.right
            readonly property var selectedResult: launcher.selectedRow()
            readonly property bool noResults: LauncherLogic.hasNoResults(searchInput.text, results.count)
            readonly property bool needsArgumentPick: selectedResult !== null
                && selectedResult.kind === "arg" && !launcher.explicitPick
                && LauncherLogic.completionForRow(selectedResult, false) !== null

            height: noResults || needsArgumentPick ? 24 : 0
            visible: height > 0
            color: Theme.steel
            font.family: Theme.displayFont
            font.pixelSize: 12
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
            text: noResults ? "Ничего не найдено. Введите /, чтобы просмотреть команды."
                : needsArgumentPick ? "↓ выберите вариант, затем Enter" : ""
        }

        // T5: полоска пароля Wi-Fi ниже подсказки результата. Своя
        // высота в расчёте body.contentHeight (выше); Enter — connect, Esc — отмена.
        Rectangle {
            id: passwordRow

            readonly property bool active: launcher.pendingWifiSsid !== ""
            anchors.top: interactionHint.bottom
            anchors.left: interactionHint.left
            anchors.right: interactionHint.right
            height: active ? 8 + 16 + 26 + (launcher.passwordError === "" ? 0 : 16) : 0
            visible: height > 0
            color: "transparent"

            Text {
                id: passwordLabel

                anchors.left: parent.left
                anchors.top: parent.top
                anchors.topMargin: 8
                height: 16
                text: "пароль «" + launcher.pendingWifiSsid + "»"
                color: Theme.steel
                font.family: Theme.displayFont
                font.pixelSize: 12
            }

            TextInput {
                id: passwordInput

                anchors.top: passwordLabel.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 26
                echoMode: TextInput.Password
                passwordCharacter: "•"
                color: launcher.passwordError === "" ? Theme.paper : Theme.blood
                font.family: Theme.displayFont
                font.pixelSize: 16
                clip: true
                focus: passwordRow.active

                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    visible: passwordInput.text === ""
                    text: "пароль сети"
                    color: Theme.steel
                    font: passwordInput.font
                }

                Keys.onReturnPressed: launcher.submitWifiPassword()
                Keys.onEnterPressed: launcher.submitWifiPassword()
                Keys.onEscapePressed: {
                    launcher.pendingWifiSsid = "";
                    launcher.passwordError = "";
                    RegistryHost.cancelWifiPassword();
                    searchInput.forceActiveFocus();
                }
            }

            Text {
                anchors.top: passwordInput.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: launcher.passwordError === "" ? 0 : 16
                visible: height > 0
                text: launcher.passwordError
                color: Theme.blood
                font.family: Theme.displayFont
                font.pixelSize: 12
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
            }
        }

        // Предпросмотр обоев: большая картинка выделенной строки wp-режима.
        // Обычный список 24px-миниатюр не даёт оценить картинку — панель 150px.
        Rectangle {
            id: previewPanel

            property var selRow: launcher.selectedRow()
            readonly property bool showWall: selRow !== null && selRow.kind === "arg"
                && typeof selRow.thumb === "string" && selRow.thumb !== ""

            anchors.top: passwordRow.bottom
            anchors.left: passwordRow.left
            anchors.right: passwordRow.right
            // 16:10 — пропорции экрана: crop предпросмотра == реальный вид обоев
            readonly property int previewHeight: Math.round(width * 10 / 16)
            readonly property real availablePreviewHeight: Math.max(0,
                launcher.maxBoxHeight - searchHeader.height - 2 * launcher.boxPadding
                - statusLine.height - separator.height - interactionHint.height
                - passwordRow.height - footerSeparator.height - footerHints.height - launcher.rowHeight)
            height: showWall ? Math.min(previewHeight, availablePreviewHeight) : 0
            visible: height > 0
            clip: true
            radius: Theme.radius
            color: "transparent"

            Behavior on height {
                NumberAnimation { duration: 140; easing.type: Easing.OutQuad }
            }

            Image {
                anchors.fill: parent
                asynchronous: true
                cache: false
                fillMode: Image.PreserveAspectCrop
                source: parent.showWall ? "file://" + parent.selRow.thumb : ""
                // Decode once at output resolution, not at each animated height.
                sourceSize: Qt.size(Math.ceil(parent.width * Screen.devicePixelRatio),
                    Math.ceil(parent.previewHeight * Screen.devicePixelRatio))
                visible: parent.showWall
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: parent.showWall ? 26 : 0
                color: Theme.ink
                opacity: 0.72

                Text {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    text: parent.parent.showWall ? parent.parent.selRow.title : ""
                    color: Theme.paper
                    font.family: Theme.displayFont
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }
            }
        }

        ListView {
            id: results

            anchors.top: previewPanel.bottom
            anchors.left: previewPanel.left
            anchors.right: previewPanel.right
            height: Math.max(0, Math.min(count * launcher.rowHeight,
                launcher.maxVisibleRows * launcher.rowHeight,
                launcher.maxBoxHeight - searchHeader.height - 2 * launcher.boxPadding
                    - statusLine.height - separator.height - interactionHint.height
                    - passwordRow.height - previewPanel.height - footerSeparator.height
                    - footerHints.height))
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            // Keep rows during fade-out, then release delegates and their images.
            model: launcher.opened || launcher.visible ? RegistryHost.rows : null

            delegate: ResultsView {
                required property int index
                required property var modelData

                width: ListView.view.width
                height: launcher.rowHeight
                row: modelData
                selected: ListView.isCurrentItem

                onActivated: {
                    results.currentIndex = index;
                    launcher.explicitPick = true; // клик — явный выбор (ревью п.1)
                    launcher.activateRow(row);
                }
            }
        }

        Rectangle {
            id: footerSeparator

            anchors.top: results.bottom
            anchors.left: results.left
            anchors.right: results.right
            height: results.count > 0 ? 1 : 0
            visible: height > 0
            color: Theme.hairline
        }

        Item {
            id: footerHints

            anchors.top: footerSeparator.bottom
            anchors.left: footerSeparator.left
            anchors.right: footerSeparator.right
            height: results.count > 0 ? 24 : 0
            visible: height > 0

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "↑↓ выбор"
                color: Theme.steel
                font.family: Theme.displayFont
                font.pixelSize: 11
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "↵ открыть"
                color: Theme.steel
                font.family: Theme.displayFont
                font.pixelSize: 11
            }
        }
    }
}
