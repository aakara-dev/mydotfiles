# data.zsh — SQL lineage, dbt, and tabular-data tooling
#
# Opt-in `data` bundle. Python CLIs come from brew/extra/uv-tools.txt via `uv tool`,
# so they are on PATH without polluting any project venv.

# ── dbt ───────────────────────────────────────────────────────────────────────
if command -v dbt &>/dev/null; then
  export DBT_PROFILES_DIR="${DBT_PROFILES_DIR:-$HOME/.dbt}"
  alias dbtr='dbt run'
  alias dbtt='dbt test'
  alias dbtb='dbt build'
  alias dbtc='dbt compile'
  alias dbts='dbt seed'
  alias dbtf='dbt run --select state:modified+ --defer --state ./target'
  alias dbtd='dbt docs generate && dbt docs serve'
  alias dbtls='dbt ls --resource-type model'
  # Lineage for one model, upstream and downstream.
  dbtdeps() { dbt ls --select "+${1:?model name}+" --resource-type model; }
fi

# ── SQL formatting / linting ──────────────────────────────────────────────────
if command -v sqlfluff &>/dev/null; then
  alias sqlfmt='sqlfluff format'
  alias sqllint='sqlfluff lint'
  # Default to the dialect you use most; override per-project in .sqlfluff.
  export SQLFLUFF_DIALECT="${SQLFLUFF_DIALECT:-oracle}"
fi

# ── Column-level lineage from raw SQL ─────────────────────────────────────────
# lineage <file.sql> [dialect]  → prints table + column lineage
# lineage --graph <file.sql>    → renders an SVG via graphviz and opens it
lineage() {
  local graph=0
  [[ "$1" == "--graph" ]] && { graph=1; shift; }
  local file="${1:?Usage: lineage [--graph] <file.sql> [dialect]}"
  local dialect="${2:-${SQLFLUFF_DIALECT:-oracle}}"

  if ! command -v sqllineage &>/dev/null; then
    print -u2 "sqllineage not installed — uv tool install sqllineage"
    return 1
  fi

  if (( graph )); then
    sqllineage -g -f "$file" --dialect "$dialect"
  else
    sqllineage -v -f "$file" --dialect "$dialect"
  fi
}

# Emit a Mermaid ER/lineage diagram for a SQL file — paste straight into
# Confluence, a Markdown doc, or a Claude/Cursor conversation.
lineage-mermaid() {
  local file="${1:?Usage: lineage-mermaid <file.sql> [dialect]}"
  local dialect="${2:-${SQLFLUFF_DIALECT:-oracle}}"
  python - "$file" "$dialect" <<'PYEOF'
import sys
from sqllineage.runner import LineageRunner

path, dialect = sys.argv[1], sys.argv[2]
sql = open(path, encoding="utf-8").read()
lr = LineageRunner(sql, dialect=dialect)

print("```mermaid")
print("graph LR")
seen = set()
for src in lr.source_tables():
    for tgt in lr.target_tables():
        s, t = str(src).replace(".", "_"), str(tgt).replace(".", "_")
        edge = (s, t)
        if edge in seen:
            continue
        seen.add(edge)
        print(f"    {s}[{src}] --> {t}[{tgt}]")
print("```")
PYEOF
}

# ── Tabular data TUIs ─────────────────────────────────────────────────────────
command -v visidata &>/dev/null && alias vd='visidata'
command -v harlequin &>/dev/null && {
  alias hqd='harlequin -a duckdb'
  alias hqp='harlequin -a postgres'
}
command -v duckdb &>/dev/null && {
  # Query a CSV/Parquet file directly: dq data.parquet "select * limit 10"
  dq() { duckdb -c "select * from '${1:?file}' ${2:+$2}"; }
}
command -v csvlens &>/dev/null && alias csv='csvlens'

# ── JVM (local PySpark / databricks-connect tests) ────────────────────────────
# Path-based, not `/usr/libexec/java_home`, so it costs no fork at startup.
if [[ -z "${JAVA_HOME:-}" && -d "$HOMEBREW_PREFIX/opt/openjdk@17" ]]; then
  export JAVA_HOME="$HOMEBREW_PREFIX/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home"
  path=("$JAVA_HOME/bin" $path)
fi

# ── Databricks ────────────────────────────────────────────────────────────────
if (( $+commands[databricks] )); then
  export DATABRICKS_CONFIG_FILE="${DATABRICKS_CONFIG_FILE:-$HOME/.databrickscfg}"
  alias dbr='databricks'
  alias dbrjl='databricks jobs list'
  alias dbrcl='databricks clusters list'
  alias dbrbv='databricks bundle validate'
  # Pick a profile from ~/.databrickscfg for this shell.
  dbrprofile() {
    local profile
    profile=$(databricks auth profiles 2>/dev/null | tail -n +2 | awk '{print $1}' |
      fzf --prompt="Databricks profile: ") || return
    export DATABRICKS_CONFIG_PROFILE="$profile"
    echo "Active profile: $profile"
  }
fi

# ── Postgres ──────────────────────────────────────────────────────────────────
if (( $+commands[psql] )); then
  alias pgl='psql -c "\l"'
  alias pgd='psql -c "\dt+"'
  pgdesc() { psql -c "\d+ ${1:?table}"; }
fi
