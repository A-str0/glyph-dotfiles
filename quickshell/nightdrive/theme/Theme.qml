pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root

    // Палитра — единый источник цветов шелла. Значения приходят из
    // theme/colors.json, который перегенерирует matugen при `wallpaper set`
    // (шаблон ~/.config/matugen/templates/colors.json.t). FileView следит за
    // файлом: смена обоев перекрашивает живой шелл БЕЗ рестарта. До первой
    // загрузки (и если json нет) работают дефолты Night Drive ниже — они же
    // в matugen-шаблоне как база.
    property color ink: "#111318"
    property color paper: "#e2e2e9"
    property color neon: "#adc7ff"
    property color plasma: "#debcdf"
    property color ember: "#bfc6dc"
    property color grass: "#7fe08c"
    property color blood: "#ffb4ab"
    property color steel: "#8e9099"

    // Дисплейный шрифт редизайна (Q1 «Тихий HUD») — Oxanium (variable):
    // часы, проценты и числовые значения; body-текст остаётся в шрифте
    // по умолчанию.
    property string displayFont: "Oxanium"
    // Роли Q1: 700 — часы/проценты/числа, 300 — подписи и лейблы-капсом;
    // 400 (по умолчанию) — трек-названия и SSID-текст.
    property int fontNumberWeight: 700
    property int fontLabelWeight: 300
    // Тонкие разделители строки-легенды (Q2): hairline из палитры.
    property color hairline: "#44474f"
    // Фон островка: тонированный ink живой палитры (перекрашивается
    // вместе с обоями). Блюр/прозрачность — только у ОКОН (effects.kdl),
    // шелл остаётся непрозрачным.
    property color islandTop: root.ink
    property color islandBottom: root.ink

    // Радиус внутренних углов рамки — совпадает со скруглением окон niri.
    property int radius: 12
    // Толщина рамки вдоль краёв экрана.
    property int frameWidth: 7
    // Q7: направление колеса на шкалах рамки. Выбор стенда — natural
    // (инверсии нет), константа оставлена крючком: перевернуть знак — true.
    property bool gaugeScrollInverted: false
    // Базовая длительность анимаций (островок и пр.).
    property int animMs: 200

    // Живая палитра: matugen переписывает json → inotify → onLoaded →
    // свойства выше перезаносятся, все биндинги шелла обновляются.
    FileView {
        id: paletteFile
        path: Quickshell.env("HOME") + "/.config/quickshell/nightdrive/theme/colors.json"
        watchChanges: true

        onLoaded: root.applyPalette(paletteFile.text())
        onFileChanged: paletteFile.reload()
    }

    // Ключи опциональны: отсутствующее не трогаем (остаётся дефолт).
    function applyPalette(text) {
        if (!text) return;
        let obj;
        try { obj = JSON.parse(text); } catch (e) { return; }
        const keys = ["ink", "paper", "neon", "plasma", "ember",
                      "grass", "blood", "steel", "hairline"];
        for (let i = 0; i < keys.length; i++) {
            const k = keys[i];
            if (typeof obj[k] === "string" && obj[k] !== "")
                root[k] = obj[k];
        }
    }
}
