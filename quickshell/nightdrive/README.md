# nightdrive

Shell для [Quickshell](https://quickshell.outfoxxed.me) под композитор
[niri]: рамка-время по периметру экрана с островком-свёрткой,
лаунчер-командная строка (глаголы + fuzzy-приложения), тихий HUD (шкалы
яркости/громкости — сама рамка), уведомления, Wi-Fi/BT, трей.

## Установка и запуск

```bash
pacman -S quickshell
```

Расположение: `~/.config/quickshell/nightdrive`. Автозапуск прописан в niri
(`~/.config/niri/config.kdl`: `spawn-at-startup "qs" "-c" "nightdrive"`).

Запуск / рестарт вручную:

```bash
qs -c nightdrive                 # лог: /tmp/qs-nightdrive.log
```

IPC:

```bash
qs -c nightdrive ipc call launcher toggle          # лаунчер
qs -c nightdrive ipc call hud nudge volume         # показать OSD-пилюлю громкости
```

Хоткеи берутся из niri binds, не из шелла: `Mod+D` — лаунчер
(`~/.config/niri/apps.kdl`); колесо мыши на шкалах рамки — яркость/громкость.

## Тихий HUD

- Рамка — сама шкала: левый Г-пробег = яркость, правый = громкость (тонкий
  3px штрих, заливка от дальнего конца верхнего отрезка через угол вниз).
- Колесо поверх любого пробега шкалы — шаг ±5%; направление natural (вниз =
  больше), инвертируется `Theme.gaugeScrollInverted`.
- Шаг показывает OSD-пилюлю у соответствующего угла островка (иконка,
  полоска, процент; полторы секунды), яркость/громкость/mute/mic —
  `Hud.nudge <kind>`, внешние шаги тоже (binds.kdl через `spawn-sh`).
- Развёрнутый островок: строка состояния (время, CPU, RAM), док системного
  трея и раздел уведомлений с текущим preview, счётчиком, Clear all и
  раскрываемой историей. Свёрнутая пилюля сохраняет время и RAM; справа
  показывает счётчик уведомлений либо название играющего трека.

## Лаунчер-командная строка (Mod+D)

Единый реестр (`logic/registry.js` — глаголы и парс ввода; строки результата —
`logic/launcher.js`): команды с аргументами (`/vol 40`, `/bright +5`,
`/wp sunset`, `/wifi`, `/bt`, `/shot area`, `/lock`, `/exit`, `/notifclear`)
плюс fuzzy-подложка по приложениям (`DesktopEntries.applications`).

- **Команды живут за слэшем**: пустой ввод — только приложения в MRU-порядке
  (`~/.local/state/nightdrive/launcher-mru.json`), без «/» идёт поиск только
  по приложениям; `/` — весь список команд, `/гром` — фильтр по командам,
  `/vol 40` — команда с аргументом.
- `/vol 40` / `/bright 75` — мгновенно (wpctl/brightnessctl), лаунчер
  закрывается, OSD-пилюля по контракту `logic/osd.js`.
- `/wp ` / `/wifi ` / `/bt ` — строки-варианты (обои с мини-превью, сети,
  устройства; пустой список — строка «сканирую…» с ресканом); статус —
  в строке под полем, лаунчер остаётся открытым.
- `/shot area|screen|win` — niri screenshot; `/lock` — swaylock; `/exit` —
  niri quit.
- `/wifi` на закрытую сеть без сохранённого профиля — поле пароля прямо в
  лаунчере (Enter — подключиться, Esc — отмена; ошибка iwctl остаётся под
  полем, пароль можно ввести ещё раз). Сети с профилем iwd подключаются без
  пароля.
- Tab — автодополнение из первой строки (строки-заглушки скана
  пропускаются); Esc — закрыть.

### Свои команды и алиасы (`commands.toml`)

Реестр настраивается в `~/.config/quickshell/nightdrive/commands.toml`
(шаблон с комментариями — `docs/commands.example.toml`; файл перечитывается
на лету, битый TOML не ломает лаунчер — статус «commands.toml: …» и прежняя
конфигурация).

```toml
[commands.music]
name = "Музыка"            # подпись строки (по умолчанию — глагол)
icon = "music"
hint = "playerctl"
args = ["play-pause", "next", "prev"]   # true — свободный хвост
params = true              # хвост передаётся как {{args}}/{{arg}}
exec = "playerctl {{arg}}"

[commands.bright]
args = ["20", "40", "60", "80", "100"]  # перекрывает встроенные пресеты: /bright

[commands.lock]
exec = "swaylock -f"       # exec перекрывает встроенное действие
# disable = true           # выключить встроенную команду

[aliases]
v = "vol"                  # алиас глагола
ff = "chromium"            # алиас-запуск: своя команда «ff»
```

Подстановки в `exec`: `{{arg}}` — выбранный вариант/хвост, `{{args}}` — весь
хвост, `{{query}}` — строка запроса, `{{1}}…{{9}}` — слова хвоста. Команда
без `exec` использует встроенное действие (если глагол встроенный), иначе —
ошибка в `errors`/статусе. `keep_open = true` не закрывает лаунчер после
запуска.

## Где что лежит

| Каталог | Содержимое |
|---|---|
| `bar/` | рамка (`Frame.qml`), шкалы на контуре (`FrameGauge.qml`), островок (`Island.qml`, `IslandPanel.qml`, `StatusRow.qml`, `NotificationPreview.qml`), док трея (`TrayDock.qml`), история уведомлений (`NotifExpand.qml`), OSD-пилюли (`Osd.qml`), точки воркспейсов (`WorkspaceDots.qml`) |
| `launcher/` | лаунчер-командная строка: поле + плоский список строк (`Launcher.qml`, `ResultsView.qml`); реестр глаголов и строки — в `logic/` |
| `services/` | синглтоны-обёртки внешних CLI: Net (iwctl/iwd), Bt (bluetoothctl), Audio (wpctl), Backlight (sysfs), Niri (niri msg), SysInfo (/proc), Notifs (FreeDesktop), Hud (nudge), RegistryHost (реестр лаунчера), Commands (tomllib-мост commands.toml). MPRIS доступен через Quickshell; название трека используется в свёрнутой пилюле. |
| `logic/` | чистые JS-модули (парсеры, fuzzy, реестр/строки лаунчера, геометрия рамки) — тестируются в node |
| `theme/` | `Theme.qml` — цвета, шрифтовые роли (Oxanium 700 числа / 300 подписи), hairline, тайминги |
| `tests/` | `node --test tests/` — unit-тесты `logic/`; `tests/qml/` — Qt Quick tests для изолированных компонентов |
| `docs/superpowers/` | планы и спеки (2026-11-30-nightdrive-shell + редизайны D/Q); отчёты задач — в неиндексируемом `.superpowers/sdd/` |

## Зависимости

- `quickshell`, `niri`
- CLI: `brightnessctl`, `wpctl` (pipewire), `playerctl` не нужен
  (Mpris напрямую), `iwctl` (iwd), `bluetoothctl`, kitty (терминальные
  команды)
- Шрифты вне репо: `~/.local/share/fonts/nightdrive/` — Oxanium (числа/текст)
  и Material Symbols Rounded (иконки, кодпоинты в
  `assets/MaterialSymbolsRounded.codepoints`)

## Известные ограничения

- WARN о несовпадении Qt 6.12.0 (QML) vs 6.12.1 (системная) — безобиден.
- Автотесты покрывают `logic/` и изолированные QML-компоненты. Проверка
  полного Quickshell UI (ховер, клики, трей и история уведомлений) требует
  ручного smoke-теста; standalone qmltestrunner не загружает `Quickshell.Io`.
- Wi-Fi через `iwctl` (iwd), не NetworkManager; станция `wlan0`, адаптер
  `phy0` и подсветка `amdgpu_bl1` захардкожены.
- Клик мимо `+N`-поповера трея закрывает его средствами niri
  (xdg_popup-grab) — не проверено статически, только вручную.
