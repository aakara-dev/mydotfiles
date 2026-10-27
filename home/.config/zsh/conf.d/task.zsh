# task.zsh — Taskwarrior helpers (+ taskwarrior-tui)

(( $+commands[task] )) || return 0

(( $+commands[taskwarrior-tui] )) && alias tui='taskwarrior-tui'
alias ta='task add'
alias td='task done'
alias tst='task start'
alias tn='task next'

# ---- Filter by Tag ----
tasktag() {
  if [[ -z "$1" ]]; then
    echo "Usage: ttag <tag>"
    return 1
  fi
  task +$1 list
}

# ---- Filter by Project ----
taskpro() {
  if [[ -z "$1" ]]; then
    echo "Usage: tproj <project>"
    return 1
  fi
  task project:$1 list
}

# ---- Task Summary ----
tasks() {
  echo "📊 Summary by Project:"
  task summary
  echo
  echo "📈 Overview by Tags:"
  task tags
}


# ---- Completed Tasks ----
taskdone() {
  local limit=${1:-10}
  echo "✅ Recently Completed Tasks (limit:$limit)"
  task completed limit:$limit
}

# ---- Tasks Due Today/Tomorrow ----
taskdue() {
  echo "📅 Tasks Due Today:"
  task due:today list
  echo
  echo "🕒 Tasks Due Tomorrow:"
  task due:tomorrow list
}

# ---- Shorthand for adding tasks with project + priority ----
taph() {
  # Usage: taph <project> <description>
  # Example: taph mvis "Finish movie visualization"
  task add project:"$1" priority:H "${@:2}"
}

tapm() {
  # Usage: tapm <project> <description>
  # Adds with medium priority
  task add project:"$1" priority:M "${@:2}"
}

tapl() {
  # Usage: tapl <project> <description>
  # Adds with low priority
  task add project:"$1" priority:L "${@:2}"
}

# ---- Beautiful Today View ----
tt() {
  local today_count=$(task due.after:today-1d or due:today or due.before:today+1d status:pending count 2>/dev/null || echo "0")
  local overdue_count=$(task +OVERDUE status:pending count 2>/dev/null || echo "0")
  local active_count=$(task +ACTIVE status:pending count 2>/dev/null || echo "0")

  # Header with date
  echo ""
  echo "╔════════════════════════════════════════════════════════════════╗"
  echo "║  📅 TODAY'S TASKS - $(date '+%A, %B %d, %Y')"
  echo "╚════════════════════════════════════════════════════════════════╝"
  echo ""

  # Statistics
  echo "📊 Quick Stats:"
  echo "   • Today's tasks: $today_count"
  echo "   • Overdue: $overdue_count"
  echo "   • Active: $active_count"
  echo ""

  # Overdue tasks (if any)
  if [ "$overdue_count" -gt 0 ]; then
    echo "🔴 OVERDUE TASKS:"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    task +OVERDUE status:pending today
    echo ""
  fi

  # Today's tasks
  if [ "$today_count" -gt 0 ]; then
    echo "📋 TODAY'S TASKS:"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    task due.after:today-1d or due:today or due.before:today+1d status:pending today
    echo ""
  else
    echo "✨ No tasks due today!!"
    echo ""
  fi

  # Active tasks
  if [ "$active_count" -gt 0 ]; then
    echo "▶️  ACTIVE TASKS:"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    task +ACTIVE status:pending
    echo ""
  fi

  # Footer
  echo "💡 Quick commands:"
  echo "   • ta \"task\" - Add new task"
  echo "   • td <id>    - Mark task as done"
  echo "   • tst <id>   - Start a task"
  echo "   • tn         - View next actions"
  echo ""
}

# ---- Backup Tasks ----
tbackup() {
  local backup_file="$HOME/.task/backup_$(date +%Y%m%d_%H%M%S).tar.gz"
  mkdir -p "$HOME/.task"
  tar -czf "$backup_file" -C "$HOME" .task
  echo "✅ Backup created: $backup_file"
}
