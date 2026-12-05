#!/usr/bin/env bash
# install.sh — модульная установка dotfiles «Night Drive».
#
# Использование:
#   ./install.sh                # интерактивное меню
#   ./install.sh <module>...    # выбрать модули явно
#   ./install.sh --list         # показать модули
#   ./install.sh --dry <module> # показать план без изменений
#
# Модули: shell niri kitty theme scripts shell-config
# Каждый модуль копирует свои файлы в $HOME (существующие бэкапятся),
# проверяет зависимости и ПРЕДЛАГАЕТ их установку (без молчивной установки).

set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_SUFFIX=".bak.dotfiles-$(date +%Y%m%d-%H%M%S)"
DRY=0

# ── цвета ─────────────────────────────────────────────────────────
if [[ -t 1 ]]; then
  C_NEON=$'\e[38;2;195;151;245m'; C_DIM=$'\e[38;2;91;103;133m'; C_RST=$'\e[0m'
else
  C_NEON=""; C_DIM=""; C_RST=""
fi
info()  { printf '%s\n' "${C_NEON}==>${C_RST} $*"; }
dim()   { printf '%s\n' "${C_DIM}$*${C_RST}"; }
die()   { printf '%s\n' "install.sh: $*" >&2; exit 1; }

# ── целевые пути ──────────────────────────────────────────────────
CONF="${XDG_CONFIG_HOME:-$HOME/.config}"
STATE_LOCAL="${XDG_DATA_HOME:-$HOME/.local/share}"

# file <src-relative> <target-absolute>
file() {
	local src="$DOTFILES_DIR/$1" dst="$2"
	[[ -f "$src" ]] || die "в репозитории нет файла: $1"
	if [[ "$DRY" == 1 ]]; then
		if [[ -e "$dst" ]] && ! cmp -s "$src" "$dst"; then
			dim "  plan: $1 → $dst (существует, будет бэкап)"
		else
			dim "  plan: $1 → $dst"
		fi
		return 0
	fi
	mkdir -p "$(dirname "$dst")"
	if [[ -e "$dst" ]] && ! cmp -s "$src" "$dst"; then
		local bak="$dst$BACKUP_SUFFIX"
		info "бэкап: $dst → $bak"
		cp -a "$dst" "$bak"
	fi
	mkdir -p "$(dirname "$dst")"
	cp "$src" "$dst"
	dim "  ok: $dst"
}

# ── зависимости: предложение установки ────────────────────────────
# deps_check "cmd1 cmd2 ..." — печатает отсутствующие, предлагает установку.
deps_check() {
	local missing=() cmd
	for cmd in $1; do
		command -v "$cmd" >/dev/null 2>&1 || missing+=("$cmd")
	done
	(( ${#missing[@]} )) || return 0
	info "не хватает программ: ${missing[*]}"
	suggest_packages "${missing[@]}"
}

# suggest_packages: карта «программа → пакет per-дистрибутив».
# Значения: pacman=, apt=, dnf=, zypper= ; пусто/«-» → печатаем подсказку.
suggest_packages() {
	local pm="" cmd pkgs=() manual=()
	if command -v pacman >/dev/null 2>&1; then pm=pacman
	elif command -v apt-get >/dev/null 2>&1; then pm=apt
	elif command -v dnf >/dev/null 2>&1; then pm=dnf
	elif command -v zypper >/dev/null 2>&1; then pm=zypper
	fi

	local name
	for cmd in "$@"; do
		name=""
		case "$cmd" in
			quickshell)
				case "$pm" in
					pacman) name="quickshell" ;;  # AUR; с yay: yay -S quickshell
					*) manual+=("quickshell: нет в репозиториях — соберите из исходников (https://quickshell.outfoxxed.me/docs/v0.3.2/type/Quickshell/) или AUR-хелпером"); ;;
				esac ;;
			niri)
				case "$pm" in
					pacman) name="niri" ;;
					*) manual+=("niri: смотрите пакеты вашего дистрибутива (https://github.com/YaLTeR/niri/wiki/Getting-Started)") ;;
				esac ;;
			kitty)      case "$pm" in pacman) name="kitty";; apt) name="kitty";; dnf) name="kitty";; zypper) name="kitty";; esac ;;
			matugen)
				case "$pm" in
					pacman) name="matugen" ;;  # AUR
					*) manual+=("matugen: cargo install matugen (https://github.com/InioX/matugen)") ;;
				esac ;;
			swaybg)     case "$pm" in pacman) name="swaybg";; apt) name="swaybg";; dnf) name="swaybg";; zypper) name="swaybg";; esac ;;
			swaylock)   case "$pm" in pacman) name="swaylock";; apt) name="swaylock";; dnf) name="swaylock";; zypper) name="swaylock";; esac ;;
			zsh)        case "$pm" in pacman) name="zsh";; apt) name="zsh";; dnf) name="zsh";; zypper) name="zsh";; esac ;;
			starship)   case "$pm" in pacman) name="starship";; apt) name="starship";; dnf) name="starship";; zypper) name="starship";; esac ;;
			eza)        case "$pm" in pacman) name="eza";; apt) name="eza";; dnf) name="eza";; zypper) name="eza";; esac ;;
			bat)        case "$pm" in pacman) name="bat";; apt) name="bat";; dnf) name="bat";; zypper) name="bat";; esac ;;
			fzf)        case "$pm" in pacman) name="fzf";; apt) name="fzf";; dnf) name="fzf";; zypper) name="fzf";; esac ;;
			atuin)      case "$pm" in pacman) name="atuin";; *) manual+=("atuin: curl --proto '=https' --tlsv1.2 -LsSf https://setup.atuin.sh | sh");; esac ;;
			zoxide)     case "$pm" in pacman) name="zoxide";; apt) name="zoxide";; dnf) name="zoxide";; zypper) name="zoxide";; esac ;;
			zeditor)    manual+=("zeditor (Zed): https://zed.dev/install"); ;;
			*)          manual+=("$cmd: установите вручную"); ;;
		esac
		[[ -n "$name" ]] && pkgs+=("$name")
	done

	if (( ${#manual[@]} )); then
		dim "  вручную:"
		local m; for m in "${manual[@]}"; do dim "    - $m"; done
	fi
	(( ${#pkgs[@]} )) || return 0

	local install_cmd
	case "$pm" in
		pacman)
			if command -v yay >/dev/null 2>&1; then install_cmd="yay -S ${pkgs[*]}"
			else install_cmd="sudo pacman -S ${pkgs[*]}"; fi ;;
		apt)    install_cmd="sudo apt install ${pkgs[*]}" ;;
		dnf)    install_cmd="sudo dnf install ${pkgs[*]}" ;;
		zypper) install_cmd="sudo zypper install ${pkgs[*]}" ;;
		*) return 0 ;;
	esac
	# pkgs могли задублироваться (kitty==kitty) — нормализуем через читаемую строку
	printf '%s\n' "  предложение: $install_cmd"
	printf '%s' "  выполнить сейчас? [y/N] "
	if [[ "$DRY" == 1 ]]; then printf '%s\n' "(dry-run — пропуск)"; return 0; fi
	local answer; read -r answer
	if [[ "$answer" =~ ^[Yy] ]]; then
		bash -c "$install_cmd"
	fi
}

# ── модули ────────────────────────────────────────────────────────

module_shell() {
	info "модуль shell: QuickShell-оболочка (Niri-only, см. README)"
	dim "  ВНИМАНИЕ: требует niri (модуль niri). На других композиторах не работает."
	file "quickshell/nightdrive/shell.qml"          "$CONF/quickshell/nightdrive/shell.qml"
	file "quickshell/nightdrive/bar/qmldir"         "$CONF/quickshell/nightdrive/bar/qmldir"
	file "quickshell/nightdrive/launcher/qmldir"    "$CONF/quickshell/nightdrive/launcher/qmldir"
	file "quickshell/nightdrive/services/qmldir"    "$CONF/quickshell/nightdrive/services/qmldir"
	file "quickshell/nightdrive/theme/qmldir"       "$CONF/quickshell/nightdrive/theme/qmldir"
	file "quickshell/nightdrive/ui/qmldir"          "$CONF/quickshell/nightdrive/ui/qmldir"
	# остальные файлы шелла — рекурсивно, кроме qmldir-дублей выше
	if [[ "$DRY" != 1 ]]; then
		(cd "$DOTFILES_DIR/quickshell/nightdrive" && find . -type f ! -name qmldir -print0) |
		while IFS= read -r -d '' f; do
			file "quickshell/nightdrive/${f#./}" "$CONF/quickshell/nightdrive/${f#./}"
		done
	else
		dim "  plan: quickshell/nightdrive/** (все файлы)"
	fi
	file "dbus/services/fr.emersion.mako.service"   "$STATE_LOCAL/dbus-1/services/fr.emersion.mako.service"
	dim "  пост-шаг: маска mako → systemctl --user mask mako.service"
	dim "  автозапуск: прописывается модулем niri (spawn-at-startup qs -c nightdrive)"
	deps_check "quickshell niri"
}

module_niri() {
	info "модуль niri: конфиг композитора"
	local f
	for f in config apps binds input layout colors animations rules effects; do
		file "niri/$f.kdl" "$CONF/niri/$f.kdl"
	done
	deps_check "niri"
}

module_kitty() {
	info "модуль kitty: терминал"
	file "kitty/kitty.conf"          "$CONF/kitty/kitty.conf"
	file "kitty/theme-current.conf"  "$CONF/kitty/theme-current.conf"
	deps_check "kitty"
}

module_theme() {
	info "модуль theme: matugen-палитра + GTK/Qt/Zed"
	# matugen: config с плейсхолдером __HOME__ → реальный $HOME
	local src="$DOTFILES_DIR/matugen/config.toml" dst="$CONF/matugen/config.toml"
	[[ -f "$src" ]] || die "в репозитории нет файла: matugen/config.toml"
	if [[ "$DRY" == 1 ]]; then
		dim "  plan: matugen/config.toml → $dst (пути __HOME__ → $HOME)"
	else
		mkdir -p "$CONF/matugen/templates"
		sed "s#__HOME__#$HOME#g" "$src" > "$dst"
		dim "  ok: $dst"
	fi
	local t
	for t in "$DOTFILES_DIR"/matugen/templates/*.t; do
		file "matugen/templates/$(basename "$t")" "$CONF/matugen/templates/$(basename "$t")"
	done
	file "gtk/settings.ini"   "$CONF/gtk-3.0/settings.ini"
	file "gtk4/settings.ini"  "$CONF/gtk-4.0/settings.ini"
	file "zed/settings.json"  "$CONF/zed/settings.json"
	file "zed/themes/night-drive.json" "$CONF/zed/themes/night-drive.json"
	file "environment.d/50-qt-wayland.conf" "$CONF/environment.d/50-qt-wayland.conf"
	dim "  пост-шаг: примените обои → wallpaper set <файл> (перегенерирует палитру)"
	deps_check "matugen"
}

module_scripts() {
	info "модуль scripts: wallpaper / nightdrive-accent / glass-cycle"
	local s
	for s in wallpaper nightdrive-accent glass-cycle; do
		file "local-bin/$s" "$HOME/.local/bin/$s"
		if [[ "$DRY" != 1 ]]; then chmod +x "$HOME/.local/bin/$s"; fi
	done
	deps_check "swaybg matugen python3 gsettings"
	dim "  gsettings входит в glib2/gsettings-desktop-schemas вашего дистрибутива"
}

module_shell_config() {
	info "модуль shell-config: zsh + prompt + утилиты"
	file "zsh/zshrc" "$HOME/.zshrc"
	deps_check "zsh starship eza bat fzf atuin zoxide zeditor"
	dim "  zsh-плагины (pacman: zsh-autosuggestions zsh-syntax-highlighting"
	dim "  zsh-you-should-use zsh-autopair zsh-history-substring-search);"
	dim "  .zshrc деградирует gracefully, если их нет"
}

MODULES=(shell niri kitty theme scripts shell-config)

usage() {
	sed -n '2,12p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

main() {
	local args=() modules=()
	while (( $# )); do
		case "$1" in
			--dry) DRY=1; shift ;;
			--list) printf '%s\n' "${MODULES[*]}"; return 0 ;;
			-h|--help) usage; return 0 ;;
			-*) die "неизвестный флаг: $1" ;;
			*) args+=("$1"); shift ;;
		esac
	done

	if [[ ${#args[@]} == 0 ]]; then
		printf '%s\n' "Модули:"
		local m
		for m in "${MODULES[@]}"; do
			printf '%s\n' "  $m"
		done
		printf '%s' "Что установить (через пробел, Enter = все): "
		local answer; read -r answer
		if [[ -z "$answer" ]]; then modules=("${MODULES[@]}"); else modules=($answer); fi
	else
		modules=()
		local a
		for a in "${args[@]}"; do
			if [[ "$a" == all ]]; then modules+=("${MODULES[@]}"); else modules+=("$a"); fi
		done
	fi

	local m
	for m in "${modules[@]}"; do
		case "$m" in
			shell)         module_shell ;;
			niri)          module_niri ;;
			kitty)         module_kitty ;;
			theme)         module_theme ;;
			scripts)       module_scripts ;;
			shell-config)  module_shell_config ;;
			*) die "неизвестный модуль: $m (доступны: all, ${MODULES[*]})" ;;
		esac
	done

	info "готово${DRY:+ (dry-run, ничего не изменено)}"
	dim "Дальше: поставьте недостающие пакеты, затем войдите в сессию niri."
	dim "Первая генерация палитры: wallpaper set <картинка> (модуль scripts + theme)."
}

main "$@"
