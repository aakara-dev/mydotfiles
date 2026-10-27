# tui.zsh — terminal UIs from brew/tui.Brewfile.

# yazi: `y` opens the file manager and cds to wherever you quit it.
if (( $+commands[yazi] )); then
  y() {
    local tmp cwd
    tmp="$(mktemp -t yazi-cwd)"
    yazi "$@" --cwd-file="$tmp"
    cwd="$(<"$tmp")"
    [[ -n "$cwd" && "$cwd" != "$PWD" ]] && builtin cd -- "$cwd"
    rm -f -- "$tmp"
  }
fi

(( $+commands[zellij] ))   && alias zj='zellij attach --create main'
(( $+commands[btm] ))      && alias top='btm'
(( $+commands[dust] ))     && alias du='dust'
(( $+commands[procs] ))    && alias pss='procs'
(( $+commands[jless] ))    && alias jl='jless'
(( $+commands[serpl] ))    && alias sr='serpl'
