#!/bin/bash
# Собрать текущие настройки этого компьютера в репозиторий (запускать на «главном» компе).
# После: git add -A && git commit -m "обновил настройки" && git push
set -euo pipefail
REPO="$(cd "$(dirname "$0")" && pwd)"
H="$REPO/home"
S="$REPO/system"

# Что берём из домашней папки (пути относительно ~)
HOME_ITEMS=(
  .zshrc
  .config/hypr
  .config/waybar
  .config/rofi
  .config/swaync
  .config/kitty
  .config/btop
  .config/htop
  .config/yazi
  .config/lazygit
  .config/bat
  .config/nvim
  .config/fastfetch
  .config/starship.toml
  .config/gtk-3.0/gtk.css
  .config/gtk-3.0/settings.ini
  .config/gtk-4.0/gtk.css
  .config/gtk-4.0/settings.ini
  .config/qt6ct
  .config/kdeglobals
  .config/dolphinrc
  .config/arkrc
  .config/uwsm
  .config/environment.d
  .config/fontconfig
  .config/mpv
  .config/xdg-terminals.list
  .config/mimeapps.list
  .config/chromium-flags.conf
  .config/code-flags.conf
  .local/bin/htop
  .local/bin/zapret-toggle
  .local/share/applications/zapret.desktop
  .local/share/applications/htop.desktop
  .local/share/color-schemes/Black.colors
)

# Системные файлы (копируются как есть, ставятся install.sh)
SYSTEM_ITEMS=(
  /etc/systemd/zram-generator.conf
  /etc/sysctl.d/99-zram.conf
  /etc/sysctl.d/99-bbr-speed.conf
  /etc/xdg/reflector/reflector.conf
  /etc/smartd.conf
  /usr/local/bin/smartd-notify
  /etc/sddm.conf.d/theme.conf
)

rm -rf "$H" "$S"
mkdir -p "$H" "$S"

for p in "${HOME_ITEMS[@]}"; do
  src="$HOME/$p"
  [[ -e $src ]] || { echo "нет: ~/$p (пропускаю)"; continue; }
  mkdir -p "$H/$(dirname "$p")"
  cp -a "$src" "$H/$p"
done

for p in "${SYSTEM_ITEMS[@]}"; do
  [[ -e $p ]] || { echo "нет: $p (пропускаю)"; continue; }
  mkdir -p "$S$(dirname "$p")"
  cp -a "$p" "$S$p"
done

# zapret (обход блокировок Discord/YouTube) — без резервных копий
if [[ -d /opt/zapret-discord ]]; then
  mkdir -p "$S/opt"
  cp -a /opt/zapret-discord "$S/opt/"
  find "$S/opt/zapret-discord" \( -name '*.bak' -o -name '*.backup' \) -delete
fi

# текущие обои
mkdir -p "$REPO/wallpapers"
if [[ -f $HOME/.cache/current-wallpaper ]]; then
  w=$(cat "$HOME/.cache/current-wallpaper"); [[ -f $w ]] && cp -a "$w" "$REPO/wallpapers/"
fi

# мусор: резервные копии, кэш питона
find "$H" "$S" \( -name '*.bak' -o -name '*.bak-*' -o -name '*.before-*' -o -name '__pycache__' \) -prune -exec rm -rf {} +

# личные исключения (файл .sync-exclude не попадает в git): по слову на строку
EXCL=$(grep -Ev '^\s*(#|$)' "$REPO/.sync-exclude" 2>/dev/null | paste -sd'|' || true)
[[ -n $EXCL ]] && sed -i -E "/($EXCL)/d" "$H/.config/mimeapps.list"

# личный путь домашней папки -> плейсхолдер (install.sh подставит свой $HOME)
grep -rlI --null "$HOME" "$H" "$S" 2>/dev/null | xargs -0 -r sed -i "s#$HOME#@HOME@#g"

# списки пакетов
mkdir -p "$REPO/packages"
# железо/загрузчик/btrfs — отдельно, install.sh решает сам
HW='^(intel-ucode|amd-ucode|limine|grub|efibootmgr|libva-nvidia-driver|linux-lts|linux-lts-headers|nvidia.*|lib32-nvidia.*|snapper|snap-pac|btrfs-assistant)$'
pacman -Qqen | grep -Ev "$HW" > "$REPO/packages/pacman.txt"
# нужны как зависимости, но явно не стоят
printf '%s\n' gtk4-layer-shell iptables >> "$REPO/packages/pacman.txt"
sort -u -o "$REPO/packages/pacman.txt" "$REPO/packages/pacman.txt"
pacman -Qqem | grep -Ev "$HW|^(yay|yay-bin|paru|paru-bin)$" | { [[ -n $EXCL ]] && grep -Ev "$EXCL" || cat; } > "$REPO/packages/aur.txt"
grep -qx sddm-astronaut-theme "$REPO/packages/aur.txt" || echo sddm-astronaut-theme >> "$REPO/packages/aur.txt"
sort -u -o "$REPO/packages/aur.txt" "$REPO/packages/aur.txt"

echo "Готово: настройки собраны в $REPO"
