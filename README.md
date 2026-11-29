# dotfiles

Мой Arch Linux на Hyprland: всё чёрное с голубыми акцентами, сверху тонкая панель waybar.

![](wallpapers/0-hyprland-balanced.png)

## Что стоит

- **Hyprland** (конфиг на Lua) + uwsm, hyprlock, hypridle, awww для обоев, hyprsunset для ночного режима
- **waybar** — часы с календарём, музыка, запись экрана, счётчик обновлений, трей
- **rofi** — меню приложений, буфер обмена, эмодзи, меню выключения
- **swaync** — уведомления, **swayosd** — громкость
- **kitty** + zsh, starship, fzf, zoxide, fastfetch
- btop, htop, yazi, lazygit, bat, eza, neovim — всё в одной палитре (Catppuccin на чёрном)
- Тема: adw-gtk3-dark, qt6ct, Papirus-Dark, курсор Breeze
- Скриншоты: grim + slurp + satty, запись: gpu-screen-recorder
- zram, ufw, snapper (если btrfs), reflector, smartd

## Установка

Ставлю Arch через `archinstall` (профиль minimal, NetworkManager, btrfs), потом:

```bash
sudo pacman -S --needed git
git clone https://github.com/MiddleXen/dotfiles ~/dotfiles
~/dotfiles/install.sh
```

Скрипт сам подбирает драйверы под железо (Intel / AMD / NVIDIA), ставит пакеты из `packages/`,
раскладывает конфиги (старые кладёт в `~/dotfiles-backup-<дата>`) и включает службы.
На ноутбуке добавляет в панель батарею, яркость и Wi-Fi.
После перезагрузки на экране входа выбрать **Hyprland (uwsm-managed)**.

Обновить репозиторий после изменений:

```bash
cd ~/dotfiles && ./sync.sh && git add -A && git commit -m "update" && git push
```

## Клавиши

| Клавиши | Что делает |
|---|---|
| `Super + Enter` | терминал |
| `Super + Space` | приложения |
| `` Super + ` `` | выпадающий терминал |
| `Super + E` / `Super + B` | файлы / браузер |
| `Super + V` | буфер обмена |
| `Super + W` / `Super + Q` | закрыть окно |
| `Super + T` / `Super + F` | плавающее / на весь экран |
| `Super + 1…0` | рабочие столы, с `Shift` — перенести окно |
| `Super + L` | блокировка |
| `Super + Esc` | выключение |
| `Super + N` | ночной режим |
| `Super + Ctrl + W` | обои |
| `Print` / `Shift + Print` / `Ctrl + Print` | скрин области / экрана / окна |
| `Alt + Print` | запись экрана |
| `Ctrl + Shift + Esc` | btop |
| `Alt + Shift` | раскладка |
