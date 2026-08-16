# jvm.zsh — Java, Scala, sbt, coursier, Spark
#
# These were missing entirely despite scala-spark agent rules referencing them.

# ── JDK selection ─────────────────────────────────────────────────────────────
# jdk 17 / jdk 21 — switch the active JDK for this shell.
jdk() {
  local ver="${1:?Usage: jdk <version>   (available: $(/usr/libexec/java_home -V 2>&1 | grep -oE '^\s+[0-9]+' | tr -d ' ' | sort -u | tr '\n' ' '))}"
  local home
  home="$(/usr/libexec/java_home -v "$ver" 2>/dev/null)" || {
    print -u2 "No JDK $ver installed. Try: brew install --cask temurin@$ver"; return 1; }
  export JAVA_HOME="$home"
  path=("$JAVA_HOME/bin" $path)
  print "JAVA_HOME=$JAVA_HOME"
  java -version
}

# ── sbt / scala ───────────────────────────────────────────────────────────────
if command -v sbt &>/dev/null; then
  alias sbtc='sbt compile'
  alias sbtt='sbt test'
  alias sbta='sbt assembly'
  alias sbtp='sbt package'
  alias sbtr='sbt run'
  alias sbtcl='sbt clean'
  # Continuous compile — recompiles on save.
  alias sbtw='sbt "~compile"'
fi

command -v scalafmt &>/dev/null && alias scalafmt-all='scalafmt --mode diff-ref=origin/main'
command -v cs &>/dev/null && alias csup='cs update'

# ── Spark ─────────────────────────────────────────────────────────────────────
if [[ -n "${SPARK_HOME:-}" ]]; then
  path=("$SPARK_HOME/bin" $path)
  alias sparksh='spark-shell'
  alias pysparksh='pyspark'
  # Submit with sane local defaults for quick iteration.
  sparklocal() {
    spark-submit --master 'local[*]' --driver-memory 4g "$@"
  }
fi

# PySpark should use the venv's interpreter, not a system python.
export PYSPARK_PYTHON="${PYSPARK_PYTHON:-python3}"
export PYSPARK_DRIVER_PYTHON="${PYSPARK_DRIVER_PYTHON:-python3}"
