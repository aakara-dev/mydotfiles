# projects-work.zsh — work project shortcuts. Inert unless $WORK_ROOT exists.
#
# Paths only. Hostnames, IPs and key filenames belong in ~/.ssh/config, which is
# machine-local and never committed. See ssh/config.template for the shape.

export WORK_ROOT="${WORK_ROOT:-$HOME/onedrive/iqvia}"
[[ -d "$WORK_ROOT" ]] || return 0

alias iqvia="cd $WORK_ROOT"
alias od='cd ~/onedrive'
alias work='cd ~/workspace'
alias pro='cd ~/onedrive/myprojects'
alias play='cd ~/onedrive/myprojects/playground'

# ── lion ──────────────────────────────────────────────────────────────────────
alias llion="cd $WORK_ROOT/lion"
alias lion="cd $WORK_ROOT/lion/lion"
alias lconfig="cd $WORK_ROOT/lion/config"

# ── bedrock ───────────────────────────────────────────────────────────────────
alias bedrock="cd $WORK_ROOT/bedrock"
alias bairflow="cd $WORK_ROOT/bedrock/airflow"
alias binfra="cd $WORK_ROOT/bedrock/cloud-infrastructure"

# ── emea ──────────────────────────────────────────────────────────────────────
alias emea="cd $WORK_ROOT/emea"
alias eairflow="cd $WORK_ROOT/emea/emea_airflw"
alias einfra="cd $WORK_ROOT/emea/emea_aks"

# ── turkey ────────────────────────────────────────────────────────────────────
alias turkey="cd $WORK_ROOT/turkey"
alias trdt="cd $WORK_ROOT/turkey/rdt"
alias tsm="cd $WORK_ROOT/turkey/supplier-management"
alias tunity="cd $WORK_ROOT/turkey/unity-catalog"
alias ttp="cd $WORK_ROOT/turkey/turkey_preprocess"

# ── other regions ─────────────────────────────────────────────────────────────
alias cese="cd $WORK_ROOT/cese"
alias poland="cd $WORK_ROOT/poland"
alias mvis="cd $WORK_ROOT/mvis"
alias sto="cd $WORK_ROOT/sto"

# ── SSH shortcuts ─────────────────────────────────────────────────────────────
# Define these as Host blocks in ~/.ssh/config instead of aliases here, so
# `ssh <name>`, scp, rsync and ProxyJump all work and nothing leaks into git:
#   ssh srv01   ssh smtp-emea   ssh runner-emea
# `sshi` (functions.zsh) gives you an fzf picker over those hosts.

# ── Long-lived central venvs (predate per-project uvenv; kept for muscle memory)
for _e in bedrock2 bedrock3 aakara lionlab mvislab; do
  [[ -d "$UV_VENV_HOME/$_e" ]] && alias "act.$_e"="workon $_e"
done
unset _e
