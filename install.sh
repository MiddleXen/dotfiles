#!/bin/bash
# =============================================================================
#  Установка моего Arch + Hyprland на новый компьютер / ноутбук.
#  Запускать ОБЫЧНЫМ пользователем (не root) на свежем Arch с интернетом:
#      git clone https://github.com/MiddleXen/dotfiles ~/dotfiles && ~/dotfiles/install.sh
#  Старые файлы, которые будут заменены, сохраняются в ~/dotfiles-backup-<дата>.
# =============================================================================
set -uo pipefail
REPO="$(cd "$(dirname "$0")" && pwd)"
BK="$HOME/dotfiles-backup-$(date +%F-%H%M)"

c_blue=$'\e[1;34m'; c_yel=$'\e[1;33m'; c_red=$'\e[1;31m'; c_off=$'\e[0m'
step() { echo; echo "${c_blue}==> $*${c_off}"; }
warn() { echo "${c_yel}!!  $*${c_off}"; }
die()  { echo "${c_red}ОШИБКА: $*${c_off}"; exit 1; }
yes_default() { local a; read -rp "$1 [Д/н] " a; [[ -z $a || $a =~ ^[YyДд] ]]; }
no_default()  { local a; read -rp "$1 [д/Н] " a; [[ $a =~ ^[YyДд] ]]; }

[[ $EUID -eq 0 ]] && die "запусти без sudo, от своего пользователя (sudo спросится сам)"
command -v pacman >/dev/null || die "это не Arch Linux"
sudo -v || die "нужен sudo"

LAPTOP=0; compgen -G "/sys/class/power_supply/BAT*" >/dev/null && LAPTOP=1
ROOT_FS=$(findmnt -no FSTYPE /)

echo "Репозиторий: $REPO"
echo "Ноутбук: $([[ $LAPTOP == 1 ]] && echo да || echo нет)   Файловая система /: $ROOT_FS"
yes_default "Начать установку?" || exit 0

# Вопросы задаём сразу, чтобы дальше всё шло само
KEEP_MONITOR=0
no_default "Монитор как на главном ПК (1920x1080, 100 Гц)? Нет — Hyprland выберет режим сам" && KEEP_MONITOR=1
WANT_ZAPRET=0
yes_default "Поставить zapret (Discord и YouTube)?" && WANT_ZAPRET=1
WANT_SNAPPER=0
[[ $ROOT_FS == btrfs ]] && yes_default "Включить снимки системы snapper (откат после неудачного обновления)?" && WANT_SNAPPER=1

GPU_CHOICE=none
if lspci | grep -qi 'vga.*nvidia\|3d.*nvidia'; then
  echo
  lspci | grep -i -E 'vga|3d'
  echo "Найдена видеокарта NVIDIA. Какой драйвер ставить?"
  echo "  1) nvidia-open  — RTX 20xx и новее, GTX 16xx"
  echo "  2) nvidia-580xx — GTX 900/1000 (как на главном ПК, GTX 1050)"
  echo "  3) не ставить"
  read -rp "Выбор [1/2/3]: " n
  case $n in 1) GPU_CHOICE=open ;; 2) GPU_CHOICE=580xx ;; *) GPU_CHOICE=none ;; esac
fi

# -----------------------------------------------------------------------------
step "1/8  pacman: цвет, быстрые загрузки, репозиторий multilib (для Steam)"
sudo sed -i 's/^#Color/Color/; s/^#\?ParallelDownloads.*/ParallelDownloads = 5/' /etc/pacman.conf
if ! grep -q '^\[multilib\]' /etc/pacman.conf; then
  sudo sed -i '/^#\[multilib\]/{s/^#//;n;s/^#//}' /etc/pacman.conf
fi
sudo pacman -Syu --noconfirm || die "не удалось обновить систему"

# -----------------------------------------------------------------------------
step "2/8  yay (установщик пакетов из AUR)"
if ! command -v yay >/dev/null; then
  sudo pacman -S --needed --noconfirm git base-devel
  tmp=$(mktemp -d)
  git clone --depth 1 https://aur.archlinux.org/yay-bin.git "$tmp/yay-bin" &&
    (cd "$tmp/yay-bin" && makepkg -si --noconfirm) || die "не удалось поставить yay"
  rm -rf "$tmp"
fi
YAY=(yay -S --needed --noconfirm --answerdiff None --answerclean None)

# -----------------------------------------------------------------------------
step "3/8  Драйверы: процессор и видеокарта"
grep -q GenuineIntel /proc/cpuinfo && sudo pacman -S --needed --noconfirm intel-ucode
grep -q AuthenticAMD /proc/cpuinfo && sudo pacman -S --needed --noconfirm amd-ucode
gpu=$(lspci | grep -i -E 'vga|3d')
if grep -qi amd <<<"$gpu" || grep -qi 'ati ' <<<"$gpu"; then
  sudo pacman -S --needed --noconfirm mesa lib32-mesa vulkan-radeon lib32-vulkan-radeon
fi
if grep -qi intel <<<"$gpu"; then
  sudo pacman -S --needed --noconfirm mesa lib32-mesa vulkan-intel lib32-vulkan-intel intel-media-driver
fi
case $GPU_CHOICE in
  open)  sudo pacman -S --needed --noconfirm linux-headers nvidia-open-dkms nvidia-utils lib32-nvidia-utils libva-nvidia-driver ;;
  580xx) sudo pacman -S --needed --noconfirm linux-headers libva-nvidia-driver
         "${YAY[@]}" nvidia-580xx-dkms nvidia-580xx-utils lib32-nvidia-580xx-utils ;;
esac
[[ $LAPTOP == 1 ]] && sudo pacman -S --needed --noconfirm brightnessctl

# -----------------------------------------------------------------------------
step "4/8  Программы из официальных репозиториев"
mapfile -t want < <(grep -Ev '^\s*(#|$)' "$REPO/packages/pacman.txt")
ok=(); missing=()
for p in "${want[@]}"; do
  if pacman -Si "$p" >/dev/null 2>&1 || pacman -Qi "$p" >/dev/null 2>&1; then ok+=("$p"); else missing+=("$p"); fi
done
((${#missing[@]})) && warn "нет в репозиториях, пропускаю: ${missing[*]}"
sudo pacman -S --needed --noconfirm "${ok[@]}" || warn "часть пакетов не поставилась — смотри вывод выше"

step "     Программы из AUR"
while read -r p; do
  [[ -z $p || $p == \#* ]] && continue
  "${YAY[@]}" "$p" || warn "не поставился из AUR: $p"
done < "$REPO/packages/aur.txt"

# -----------------------------------------------------------------------------
step "5/8  Настройки (dotfiles) → домашняя папка"
cd "$REPO/home"
while IFS= read -r -d '' f; do
  rel=${f#./}; dest="$HOME/$rel"
  if [[ -e $dest || -L $dest ]]; then
    mkdir -p "$BK/$(dirname "$rel")"; cp -a "$dest" "$BK/$rel"
  fi
  mkdir -p "$(dirname "$dest")"
  cp -a "$f" "$dest"
  grep -qI '@HOME@' "$dest" 2>/dev/null && sed -i "s#@HOME@#$HOME#g" "$dest"
done < <(find . \( -type f -o -type l \) -print0)
cd "$REPO"
[[ -d $BK ]] && echo "Старые файлы сохранены в $BK"

mkdir -p "$HOME/Pictures/Wallpapers" "$HOME/Pictures/Screenshots" "$HOME/.cache"
if compgen -G "$REPO/wallpapers/*" >/dev/null; then
  cp -n "$REPO"/wallpapers/* "$HOME/Pictures/Wallpapers/"
  first=$(command ls "$REPO/wallpapers" | head -1)
  echo "$HOME/Pictures/Wallpapers/$first" > "$HOME/.cache/current-wallpaper"
fi

HL="$HOME/.config/hypr/hyprland.lua"
if [[ $KEEP_MONITOR == 0 ]]; then
  sed -i 's/mode     = "1920x1080@100"/mode     = "preferred"/' "$HL"
fi

if [[ $LAPTOP == 1 ]]; then
  echo "Ноутбук: добавляю батарею, яркость и Wi-Fi в панель, клавиши яркости"
  python3 - "$HOME/.config/waybar/config.jsonc" <<'EOF'
import json, re, sys
p = sys.argv[1]
txt = open(p).read()
cfg = json.loads(re.sub(r'^\s*//.*$', '', txt, flags=re.M))
right = cfg["modules-right"]
for m in ("network", "backlight", "battery"):
    if m not in right:
        right.insert(right.index("pulseaudio"), m)
cfg.setdefault("network", {"format-wifi": "󰖩  {essid}", "format-ethernet": "󰈀", "format-disconnected": "󰖪",
                           "on-click": "nm-connection-editor", "tooltip": False})
cfg.setdefault("backlight", {"format": "󰃠  {percent}%", "on-scroll-up": "brightnessctl set 5%+",
                             "on-scroll-down": "brightnessctl set 5%-", "tooltip": False})
cfg.setdefault("battery", {"format": "{icon}  {capacity}%", "format-charging": "󰂄  {capacity}%",
                           "format-icons": ["󰁺", "󰁼", "󰁾", "󰂀", "󰁹"],
                           "states": {"warning": 25, "critical": 10}, "tooltip": False})
open(p, "w").write(json.dumps(cfg, ensure_ascii=False, indent=2) + "\n")
EOF
  grep -q XF86MonBrightnessUp "$HL" || cat >> "$HL" <<'EOF'

-- Ноутбук: яркость экрана (добавлено install.sh)
hl.bind("XF86MonBrightnessUp",   exec("swayosd-client --brightness raise"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", exec("swayosd-client --brightness lower"), { locked = true, repeating = true })
EOF
fi

# -----------------------------------------------------------------------------
step "6/8  Системные настройки (zram, сеть, зеркала, диск, экран входа)"
cd "$REPO/system"
while IFS= read -r -d '' f; do
  rel=${f#.}
  [[ $rel == /opt/* ]] && continue                   # zapret отдельно
  [[ $rel == /etc/sddm.conf.d/* ]] && ! pacman -Qq sddm-astronaut-theme >/dev/null 2>&1 && continue
  [[ -e $rel ]] && { sudo mkdir -p "$BK/system$(dirname "$rel")"; sudo cp -a "$rel" "$BK/system$rel"; }
  sudo install -D -m "$(stat -c %a "$f")" "$f" "$rel"
done < <(find . -type f -print0)
cd "$REPO"
sudo sysctl --system >/dev/null

if [[ $WANT_ZAPRET == 1 && -d $REPO/system/opt/zapret-discord ]]; then
  sudo mkdir -p /opt
  sudo cp -a "$REPO/system/opt/zapret-discord" /opt/
  sudo chown -R root:root /opt/zapret-discord
  sudo cp /opt/zapret-discord/zapret-discord.service /etc/systemd/system/
  sudo systemctl daemon-reload
  sudo systemctl enable zapret-discord.service
fi

if [[ $WANT_SNAPPER == 1 ]]; then
  sudo pacman -S --needed --noconfirm snapper snap-pac btrfs-assistant
  if ! sudo snapper list-configs 2>/dev/null | grep -q '^root'; then
    if mountpoint -q /.snapshots; then             # archinstall уже сделал @.snapshots
      sudo umount /.snapshots && sudo rmdir /.snapshots
      sudo snapper -c root create-config / &&
        sudo btrfs subvolume delete /.snapshots >/dev/null &&
        sudo mkdir /.snapshots && sudo mount -a && sudo chmod 750 /.snapshots
    else
      sudo snapper -c root create-config /
    fi || warn "snapper не настроился — можно сделать позже через btrfs-assistant"
  fi
  sudo systemctl enable snapper-timeline.timer snapper-cleanup.timer
fi

# -----------------------------------------------------------------------------
step "7/8  Службы"
for s in NetworkManager sddm power-profiles-daemon ufw smartd systemd-timesyncd reflector.timer paccache.timer; do
  sudo systemctl enable "$s" 2>/dev/null || warn "не включилась служба $s"
done
sudo ufw default deny incoming >/dev/null; sudo ufw default allow outgoing >/dev/null; sudo ufw --force enable >/dev/null
systemctl --user enable swaync.service 2>/dev/null || warn "swaync включится после первого входа: systemctl --user enable swaync"
systemctl --user mask dunst.service 2>/dev/null || true
xdg-user-dirs-update 2>/dev/null || true
fc-cache -f >/dev/null

# -----------------------------------------------------------------------------
step "8/8  Оболочка zsh"
[[ $(getent passwd "$USER" | cut -d: -f7) == */zsh ]] || chsh -s /usr/bin/zsh || warn "смени оболочку сам: chsh -s /usr/bin/zsh"

echo
echo "${c_blue}Готово!${c_off} Перезагрузись и на экране входа выбери сессию «Hyprland (uwsm-managed)»."
