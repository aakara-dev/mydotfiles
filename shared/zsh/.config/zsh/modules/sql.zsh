# sql.zsh — Postgres and Oracle clients
#
# Connection details come from the sops-encrypted env (PGHOST/PGUSER/... and
# ORACLE_* ). Nothing here contains a credential.

# ── Postgres ──────────────────────────────────────────────────────────────────
if command -v psql &>/dev/null; then
  alias pg='psql'
  alias pgl='psql -c "\l"'          # list databases
  alias pgd='psql -c "\dt+"'        # list tables with sizes
  # Table definition: pgdesc <table>
  pgdesc() { psql -c "\d+ ${1:?table}"; }
  # Slowest queries currently running.
  alias pgslow='psql -c "select pid, now()-query_start as dur, state, left(query,80) as query from pg_stat_activity where state <> '"'"'idle'"'"' order by dur desc;"'
fi
command -v pgcli &>/dev/null && alias pgc='pgcli'

# ── Oracle ────────────────────────────────────────────────────────────────────
# Requires Oracle Instant Client:
#   brew tap InstantClientTap/instantclient
#   brew install instantclient-basic instantclient-sqlplus
if command -v sqlplus &>/dev/null; then
  export NLS_LANG="${NLS_LANG:-AMERICAN_AMERICA.AL32UTF8}"
  export NLS_DATE_FORMAT="${NLS_DATE_FORMAT:-YYYY-MM-DD HH24:MI:SS}"
  alias sqlp='sqlplus -S'
  # Run a .sql file against a TNS alias: ora <tns> <file.sql>
  ora() { sqlplus -S "${ORACLE_USER}/${ORACLE_PASSWORD}@${1:?tns alias}" @"${2:?file.sql}"; }
fi
[[ -d "$HOME/Oracle/instantclient" ]] && export ORACLE_HOME="$HOME/Oracle/instantclient"

# ── usql — one client for every database ──────────────────────────────────────
if command -v usql &>/dev/null; then
  alias us='usql'
  # usql pg://…  ora://…  databricks://…  duckdb://file.db
fi

# ── Generic ───────────────────────────────────────────────────────────────────
# Open the SQL file under the cursor in the right TUI for its dialect.
command -v lazysql &>/dev/null && alias lsql='lazysql'
