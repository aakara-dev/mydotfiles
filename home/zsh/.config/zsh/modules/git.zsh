# git.zsh — Git environment config

export GIT_EDITOR="${EDITOR:-nvim}"

# delta (better diffs) — configured in ~/.gitconfig
command -v delta &>/dev/null && export GIT_PAGER="delta"

# gh completion lives in github.zsh.
_cached_source glab glab completion -s zsh
