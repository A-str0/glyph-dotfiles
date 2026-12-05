"use strict";

// Карта имя→codepoint для Material Symbols Rounded. Источник истины —
// assets/MaterialSymbolsRounded.codepoints (версия таблицы совпадает с
// установленным шрифтом). Сюда попадают только иконки, реально используемые
// шеллом — полный список (~4k имён) в память не тянем; новые иконки добавлять
// руками из таблицы. Использование: QML `import "../logic/icons.js" as Icons`
// (ui/MaterialIcon.qml); node --test (tests/icons.test.js).
const CP = {
  wifi: 0xe63e,
  bluetooth: 0xe1a7,
  bolt: 0xea0b,
  battery_full: 0xe1a5,
  battery_charging_full: 0xe1a3,
  memory: 0xe322,
  hard_drive: 0xf80e,
  monitor: 0xef5b,
  search: 0xef7a,
  lock: 0xe899,
  logout: 0xe9ba,
  restart_alt: 0xf053,
  power_settings_new: 0xf8c7,
  screenshot_monitor: 0xec08,
  close: 0xe5cd,
  notifications: 0xe7f5,
  // Built-in /notifclear command in logic/registry.js.
  delete_sweep: 0xe16c,
  pause: 0xe034,
  play_arrow: 0xe037,
  skip_next: 0xe044,
  skip_previous: 0xe045,
  volume_up: 0xe050,
  // Кастомные команды commands.toml: дефолтная иконка терминала.
  terminal: 0xeb8e,
  brightness_6: 0xe3ab,
  // Q6: OSD-пилюля (bar/Osd.qml) — mute-варианты громкости/микрофона и яркость.
  volume_off: 0xe04f,
  mic: 0xe31d,
  mic_off: 0xe02b,
  brightness_high: 0xe1ac,
  check: 0xe668,
  refresh: 0xe5d5,
  arrow_back: 0xe5c4,
  arrow_forward: 0xe5c8,
  cancel: 0xe888,
  chevron_right: 0xe5cc,
  graphic_eq: 0xe1b8,
  dns: 0xe875,
  lan: 0xeb2f,
  // Collapsed island track indicator (bar/Island.qml).
  music_note: 0xe405,
  // T14 (D5): иконки действий/оконных команд; screenshot — иконка глагола
  // shot реестра (2026-12-01-launcher-cmdline).
  bedtime: 0xf159,
  screenshot: 0xf056,
  screenshot_region: 0xf7d2,
  fullscreen: 0xe5d0,
  fit_screen: 0xea10,
  flip_to_front: 0xe883,
  center_focus_strong: 0xe3b4,
  aspect_ratio: 0xe85b,
  space_dashboard: 0xe66b,
  code: 0xe86f,
  // Q8 (task 19): иконка строки секции «БУФЕР» лаунчера.
  content_copy: 0xe14d,
  // Task 19.1 (C): иконка секции «ИЗОБРАЖЕНИЕ» буфера лаунчера (cp снят
  // с assets/MaterialSymbolsRounded.codepoints).
  image: 0xe3f4,
  // Вид обоев лаунчера: строка каталога и строка «случайные обои».
  wallpaper: 0xe1bc,
  casino: 0xeb40,
};

// cp(name): codepoint глифа числом. На неизвестном имени кидает — опечатка
// в имени иконки должна падать громко (тесты), в QML MaterialIcon глотает
// в warning + пустой глиф (падение биндинга не должно ронять шелл).
// hasOwnProperty: имена вроде "constructor" не должны прилетать из прототипа.
function cp(name) {
  const code = Object.prototype.hasOwnProperty.call(CP, name) ? CP[name] : undefined;
  if (code === undefined) throw new Error("unknown icon name: " + name);
  return code;
}

if (typeof module !== "undefined") module.exports = { cp };
