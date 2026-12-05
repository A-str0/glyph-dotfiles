# ~/.config/starship.toml — «NIGHT DRIVE»
# Концепт: скруглённые неоновые «пилюли»-сегменты на тёмном фоне.
# Каждый модуль — самодостаточная пилюля: пустой модуль исчезает целиком.
# Строка 1: каталог → git → языки → время команды → часы. Строка 2: ❯
#
# ─────────────────────────────────────────────────────────────
#  ТЕМА ЖИВЁТ ТОЛЬКО В ПАЛИТРЕ: поменяй 8 цветов в
#  [palettes.night-drive] — и перекрасится весь промпт.
#  (Важно: add_newline/format/palette обязаны стоять выше таблиц.)
# ─────────────────────────────────────────────────────────────

add_newline = false
palette = "night-drive"

format = """$directory\
$git_branch\
$git_status\
$nodejs\
$python\
$rust\
$golang\
$cmd_duration\
$time\
$line_break\
$status$character"""

[palettes.night-drive]
# ░ ПАЛИТРА «NIGHT DRIVE» — СГЕНЕРИРОВАНА matugen (wallpaper set) ░
ink    = "{{colors.surface.default.hex}}"   # фон пилюль (тёмный асфальт)
paper  = "{{colors.on_surface.default.hex}}"   # основной текст в пилюлях
neon   = "{{colors.primary.default.hex}}"   # акцент №1: каталог, голова поезда
plasma = "{{colors.tertiary.default.hex}}"   # акцент №2: git
ember  = "{{colors.secondary.default.hex}}"   # предупреждения: время команды
grass  = "#7fe08c"   # успех: ❯ (фиксированный — семантика, не от обоев)
blood  = "{{colors.error.default.hex}}"   # ошибки: exit ≠ 0, read-only
steel  = "{{colors.outline.default.hex}}"   # вторичный текст: языки, часы

# ── Пилюля каталога ─────────────────────────────────────────
[directory]
style = "bg:neon fg:ink"
format = "[ $path ]($style)[](fg:neon)"
home_symbol = ""
truncation_length = 4
read_only = " 󰌶"

[directory.substitutions]
"Documents" = "󰈙"
"Downloads" = ""
"Music" = "󰝚"
"Pictures" = "󰉏"
"Projects" = "󰈮"

# ── Пилюля git ──────────────────────────────────────────────
[git_branch]
style = "bg:ink fg:plasma"
format = " [](fg:ink)[  $branch(:$remote_branch) ]($style)[](fg:ink)"

[git_status]
style = "bg:ink fg:paper"
ahead = "↑${count}"
behind = "↓${count}"
diverged = "↑${ahead_count}↓${behind_count}"
format = " ([](fg:ink)[ $all_status$ahead_behind ]($style)[](fg:ink))"

# ── Пилюли языков (появляются только в проектах) ────────────
[nodejs]
style = "bg:steel fg:paper"
format = " [](fg:steel)[ $symbol$version ]($style)[](fg:steel)"

[python]
style = "bg:steel fg:paper"
format = " [](fg:steel)[ $symbol$version ]($style)[](fg:steel)"

[rust]
style = "bg:steel fg:paper"
format = " [](fg:steel)[ $symbol $version ]($style)[](fg:steel)"

[golang]
style = "bg:steel fg:paper"
format = " [](fg:steel)[ $symbol$version ]($style)[](fg:steel)"

# ── Время и часы ────────────────────────────────────────────
[cmd_duration]
min_time = 2000
format = " [ 󰔛 $duration](fg:ember)"

[time]
disabled = false
format = " [ 󰅐 $time](fg:steel)"
time_format = "%H:%M"

# ── Строка 2: статус и ❯ ────────────────────────────────────
[status]
disabled = false
style = "fg:blood"
format = "[$symbol $common_meaning$signal_name$maybe_int ](fg:blood)"

[character]
success_symbol = "[❯](fg:grass bold)"
error_symbol = "[❯](fg:blood bold)"
