# Glyph dotfiles

Тёмная тема и оболочка для Linux: рамка-«островок» на QuickShell, композитор
niri, живая палитра из обоев (matugen), zsh + starship, kitty.

**Важно:** QuickShell-шелл работает **только с niri** (использует `niri msg`
для рабочих столов, окон и скриншотов). Другие композиторы не поддерживаются;
git и Kitty можно использовать отдельно от шелла.

## Состав

| Каталог | Что это | Устанавливается модулем |
|---|---|---|
| `quickshell/nightdrive/` | оболочка: рамка, островок (часы/CPU/RAM/трей/уведомления), лаунчер Mod+D | `shell` |
| `niri/` | конфиги композитора (модульный kdl) | `niri` |
| `kitty/` | терминал | `kitty` |
| `matugen/` | исходники палитры: шаблоны → starship, niri, kitty, GTK, Qt, Zed, шелл | `theme` |
| `gtk/`, `gtk4/`, `zed/`, `environment.d/` | ручные части GTK/Zed/окружения | `theme` |
| `local-bin/` | `wallpaper`, `nightdrive-accent`, `glass-cycle` | `scripts` |
| `zsh/` | `~/.zshrc` | `shell-config` |
| `dbus/services/` | заглушка, чтобы mako не перехватывал уведомления | `shell` |

Сгенерированные файлы (`niri/colors.kdl`, `kitty/theme-current.conf`,
`zed/themes/night-drive.json`) лежат как рабочие дефолты; `wallpaper set`
перегенерирует их из шаблонов matugen на вашей машине.

## Установка

```sh
git clone <repo> ~/dotfiles && cd ~/dotfiles
./install.sh            # интерактивное меню
./install.sh shell niri # или явно
./install.sh --dry all  # посмотреть план (см. ниже: --dry + модули)
```

Установщик **не ставит пакеты молча**: он печатает, чего не хватает,
предлагает команду установки (pacman/yay/apt/dnf/zypper) и ждёт `y/N`.
Для пакетов вне репозиториев печатает ссылку/команду.

## После установки

1. Модуль `shell`: `systemctl --user mask mako.service` (уведомления рисует шелл).
2. Модули `theme` + `scripts`: `wallpaper set ~/Pictures/Wallpapers/…` —
   применит обои и сгенерирует палитру для всех приложений.
3. Войдите в сессию niri: шелл и обои стартуют из `niri/config.kdl`
   (`spawn-at-startup`).
4. Горячие клавиши — в `niri/binds.kdl` и `niri/apps.kdl` (`Mod+D` — лаунчер).

## Изменение конфигов

Правьте файлы в репозитории и повторяйте `./install.sh <модуль>`:
существующие отличающиеся файлы бэкапятся (`*.bak.dotfiles-*`).
Палитра правится только через шаблоны `matugen/templates/` — сгенерированные
файлы помечены «СГЕНЕРИРОВАНО matugen».

## Название

«Glyph» — имя репозитория; тема и шелл внутри по-прежнему называются Night Drive (переименование внутренней темы не входило в задачу).
Внутреннее имя конфига QuickShell (`qs -c nightdrive`) менять нельзя без правки
автозапуска и хоткеев в niri.
