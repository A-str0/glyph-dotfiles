pragma Singleton

import QtQuick

// Q6: диспетчер наджей — пассивный, state не хранит. Вызовы: IpcHandler "hud"
// (shell.qml — XF86-цепочки из ~/.config/niri/binds.kdl) и edge-scroll рамки
// (bar/Frame.qml, silent). kind: "volume" | "mute" | "mic" | "brightness".
// Item, а не QtObject: синглтону нужны дети-объекты (см. SysInfo.qml) — здесь
// детей нет, Item для единообразия с остальными сервисами.
Item {
    id: root

    // Показ OSD (bar/Osd.qml): kind для отображения. silent-наджи (edge-scroll,
    // каждый шаг колеса) OSD не открывают — иначе пилюля моргает на каждый %.
    signal osdSignal(string kind)

    // opts.silent → только немедленный refresh сервиса, без OSD.
    function nudge(kind, opts) {
        // Немедленное чтение wpctl/sysfs: значение шкал меняется в кадре,
        // не дожидаясь поллинга (audio 2 s, backlight 1 s).
        if (kind === "brightness") Backlight.refresh();
        else Audio.refresh(); // volume | mute | mic — wpctl sink + source

        if (!opts || !opts.silent) root.osdSignal(kind);
    }
}
