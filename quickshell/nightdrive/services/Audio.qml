pragma Singleton

import QtQuick
import Quickshell.Io
import "../logic/audio.js" as AudioLogic

// Громкость/мьют для шкалы на рамке (bar/FrameGauge.qml).
// Pipewire API quickshell 0.3.2 не отдаёт volume/muted: node PROPS не
// обрабатываются, свойства узла пусты, а громкость этой системы управляется
// через device route WirePlumber — проверено 2026-11-30: defaultAudioSink.audio
// существует, но volume=0/volumes=[] навсегда, даже после wpctl set-volume.
// Поэтому поллим `wpctl get-volume` раз в две секунды (Q6: мгновенность даёт
// ipc-надж через services/Hud.qml, поллинг — fallback для сторонних изменений).
// Пересмотреть на Pipewire API после обновления quickshell.
// Item, а не QtObject: синглтону нужны дети-объекты (Timer/Process) —
// на этом падает компиляция синглтона (см. SysInfo.qml).
Item {
    id: root

    // Заполнение шкалы громкости, [0..1].
    property real value: 0
    property bool muted: false

    // Микрофон (Q6: надж mic от XF86AudioMicMute): громкость/мьют дефолтного
    // источника, [0..1] / bool. Тот же формат ответа wpctl — тот же парсер.
    property real micValue: 0
    property bool micMuted: false

    Timer {
        interval: 2000
        running: true
        triggeredOnStart: true
        repeat: true

        onTriggered: root.refresh()
    }

    // Q6: немедленное чтение wpctl вместо ожидания поллинга — вызывает
    // Hud.nudge(...) (XF86-цепочка в binds.kdl, edge-scroll). Занятый процесс —
    // НЕ дроп, а коалесинг (T17 review P1): флаг перезапускает чтение сразу по
    // выходу, иначе последний надж бёрста теряется и OSD/шкала держат устаревшее
    // значение полный hold (1.5s) + до 2s поллинга; застрявший wpctl вообще
    // лишает поллинг само-лечения (перезапуск идёт через тот же guard).
    property bool _volumeReread: false
    property bool _micReread: false
    function refresh() {
        if (volumeProc.running) root._volumeReread = true; else volumeProc.running = true;
        if (micProc.running) root._micReread = true; else micProc.running = true;
    }

    Process {
        id: volumeProc
        command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"]

        stdout: StdioCollector {
            onStreamFinished: {
                root.apply(this.text);
                if (root._volumeReread) {
                    root._volumeReread = false;
                    volumeProc.running = true;
                }
            }
        }
    }

    Process {
        id: micProc
        command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SOURCE@"]

        stdout: StdioCollector {
            // Пустой/битый вывод (нет источника) — прежние значения, как в apply().
            onStreamFinished: {
                const res = AudioLogic.parseWpctlVolume(this.text);
                if (!res.ok) return;
                root.micValue = res.value;
                root.micMuted = res.muted;
                if (root._micReread) {
                    root._micReread = false;
                    micProc.running = true;
                }
            }
        }
    }

    // Пустой/битый вывод (wpctl споткнулся, синка нет) — оставляем прежние
    // значения: ноль показывать нельзя, это ложное «звук убран».
    function apply(raw) {
        const res = AudioLogic.parseWpctlVolume(raw);
        if (!res.ok) return;
        root.value = res.value;
        root.muted = res.muted;
    }
}
