import QtQuick

import "../logic/icons.js" as Icons

// Глиф Material Symbols Rounded, отрендеренный как текст (шрифт — иконки:
// assets/MaterialSymbolsRounded.codepoints ↔ logic/icons.js).
// Глотаем исключение cp() на неизвестном имени: warning + пустая строка,
// чтобы опечатка в имени не роняла биндинг живого шелла (тесты ловят громко).
Text {
    // Имя иконки из таблицы codepoints (см. logic/icons.js).
    property string name: ""
    // Заливка глифа через переменную ось FILL (Qt 6.7+, font.variableAxes).
    // По умолчанию залитый — редизайн (D3/D5) использует FILL 1.
    property bool fill: true
    // Размер глифа в px (алиас font.pixelSize — иконки задают одним числом).
    property int pixelSize: 24

    text: {
        if (name === "") return "";
        try {
            return String.fromCodePoint(Icons.cp(name));
        } catch (e) {
            console.warn("MaterialIcon: unknown icon name:", name);
            return "";
        }
    }
    font.family: "Material Symbols Rounded"
    // Скобки вокруг литерала: иначе QML может разобрать { } как блок.
    font.variableAxes: ({ "FILL": fill ? 1 : 0, "wght": 400 })
    font.pixelSize: pixelSize
}
