# ~/.zshrc

export PATH="$HOME/.local/bin:$PATH"
export EDITOR=nvim
export VISUAL=nvim

# История
HISTFILE=~/.zsh_history
HISTSIZE=50000
SAVEHIST=50000
setopt SHARE_HISTORY HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE HIST_REDUCE_BLANKS
setopt AUTO_CD INTERACTIVE_COMMENTS NO_BEEP

# Автодополнение (с подсветкой и без учёта регистра)
fpath=(/usr/share/zsh/site-functions $fpath)
autoload -Uz compinit && compinit -d ~/.cache/zcompdump
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"

# Клавиши: Ctrl+←/→ по словам, Home/End, Delete, поиск по истории стрелками
bindkey -e
bindkey '^[[1;5C' forward-word
bindkey '^[[1;5D' backward-word
bindkey '^[[H' beginning-of-line
bindkey '^[[F' end-of-line
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search; zle -N down-line-or-beginning-search
bindkey '^[[A' up-line-or-beginning-search
bindkey '^[[B' down-line-or-beginning-search


# Ctrl+A — выделить всю команду (как в обычных программах); Backspace/Delete/ввод заменяют выделенное
_select_all() { MARK=0; CURSOR=${#BUFFER}; REGION_ACTIVE=1 }
_region_backspace() { if (( REGION_ACTIVE )); then zle kill-region; else zle backward-delete-char; fi }
_region_delete() { if (( REGION_ACTIVE )); then zle kill-region; else zle delete-char; fi }
_region_self_insert() { if (( REGION_ACTIVE )); then zle kill-region; fi; zle .self-insert }
zle -N _select_all; zle -N _region_backspace; zle -N _region_delete; zle -N self-insert _region_self_insert
bindkey '^A' _select_all
bindkey '^?' _region_backspace
bindkey '^H' _region_backspace
bindkey '^[[3~' _region_delete
bindkey '^[[H' beginning-of-line

# Плагины
source /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
source /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh

# fzf: Ctrl+R — поиск по истории, Ctrl+T — поиск файла, Alt+C — перейти в папку
source <(fzf --zsh)
export FZF_DEFAULT_COMMAND='fd --type f --hidden --exclude .git'
export FZF_DEFAULT_OPTS='--height 40% --layout=reverse --border --color=bg+:#1a1a1a,hl:#89b4fa,hl+:#89b4fa,pointer:#89b4fa'

# zoxide: z <часть имени папки>
eval "$(zoxide init zsh)"

# Алиасы
alias ls='eza --icons --group-directories-first'
alias ll='eza -lh --icons --group-directories-first --git'
alias la='eza -lah --icons --group-directories-first --git'
alias tree='eza --tree --icons'
alias cat='bat --paging=never --style=plain'
alias grep='grep --color=auto'
alias sudo='sudo '
alias lg='lazygit'
alias y='yazi'
alias update='~/.config/hypr/scripts/sys-update'
alias cleanup='sudo pacman -Rns $(pacman -Qdtq)'


# Строка приглашения
eval "$(starship init zsh)"

# Логотип и характеристики ПК при открытии kitty (не во вложенных оболочках, nvim и ssh)
if [[ $TERM == xterm-kitty && -z $FASTFETCH_SHOWN && -z $NVIM && -z $SSH_TTY ]]; then
  export FASTFETCH_SHOWN=1
  fastfetch
fi
