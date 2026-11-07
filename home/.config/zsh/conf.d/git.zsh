# git.zsh — Git environment config. gh/glab completions are cached by .zshrc.

export GIT_EDITOR="${EDITOR:-nvim}"

# delta (better diffs) — configured in ~/.gitconfig
(( $+commands[delta] )) && export GIT_PAGER="delta"
