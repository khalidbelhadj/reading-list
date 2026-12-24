#!/bin/zsh
# Deletes Xcode and Swift build folders (apple/build, apple/.build) from git
# worktrees that have been idle for a while. Each one is 5-10 GB. Never touches
# code, branches or the main checkout.
#
#   scripts/clean-builds.sh          is it scheduled, and what would it clear?
#   scripts/clean-builds.sh run      clear idle worktrees now
#   scripts/clean-builds.sh start    run every hour in the background
#   scripts/clean-builds.sh stop     stop running in the background
#   scripts/clean-builds.sh log      what it has cleared, newest last
#
# A worktree is kept if a process is running from it, or if any file in it
# changed in the last 6 hours (IDLE_HOURS=n to change; "start" remembers it).
set -euo pipefail
PATH=/usr/bin:/bin:/usr/sbin:/sbin

script=${0:A}
label=com.khalidbelhadj.readinglist.clean-builds
plist=$HOME/Library/LaunchAgents/$label.plist
# launchd runs a copy, so switching branches or removing a worktree can't break it.
installed="$HOME/Library/Application Support/Reading List Clean Builds/clean-builds.sh"
log=${CLEAN_BUILDS_LOG:-$HOME/Library/Logs/reading-list-clean-builds.log}
idle_hours=${IDLE_HOURS:-6}
repo=${CLEAN_BUILDS_REPO:-${script:h}}

[[ $idle_hours == <1-> ]] || { print -u2 "IDLE_HOURS must be a whole number of hours, 1 or more"; exit 2; }

note() {
  mkdir -p "${log:h}"
  print -r -- "$(date '+%Y-%m-%d %H:%M:%S')  $1" >>"$log"
}

fail() {
  note "failed: $1"
  print -u2 -r -- "$1"
  exit 1
}

gigabytes() { printf '%.1f GB' $(( $1 / 1048576.0 )); }

free_space() { df -h "$HOME" | awk 'NR == 2 { print $4 }'; }

# The first process whose working directory or command line is inside $1.
process_in() {
  local folders commands
  folders=$(lsof -a -u $UID -d cwd -Fpn 2>/dev/null | awk '/^p/ { pid = substr($0, 2) } /^n/ { print pid, substr($0, 2) }') || true
  commands=$(ps -axww -o pid=,command=) || true
  # Without a process list nothing can be called idle.
  [[ -n $folders && -n $commands ]] || { print "unknown"; return; }
  FOLDER=$1 awk '
    index($0 "\n", ENVIRON["FOLDER"] "/") || index($0 "\n", ENVIRON["FOLDER"] "\n") { print $1; exit }
  ' <<<"$folders"$'\n'"$commands"
}

# When a file in $1 last changed, or its branch last moved, in epoch seconds.
last_touched() {
  local git_folder
  git_folder=$(git -C "$1" rev-parse --absolute-git-dir 2>/dev/null) || return 0
  {
    find "$1" \( -name node_modules -o -name .git \) -prune -o -type f -exec stat -f %m {} + 2>/dev/null || true
    stat -f %m "$git_folder/logs/HEAD" 2>/dev/null || true
  } | sort -n | tail -1
}

# Sets verdict (clear or keep) and reason for the worktree $1.
judge() {
  local pid touched hours
  verdict=keep
  pid=$(process_in "$1")
  if [[ $pid == unknown ]]; then reason="could not list processes"; return; fi
  if [[ -n $pid ]]; then
    reason="running: $(basename "$(ps -o comm= -p $pid 2>/dev/null || print process)") (pid $pid)"
    return
  fi
  touched=$(last_touched "$1")
  if [[ -z $touched ]]; then reason="could not tell when it was last used"; return; fi
  hours=$(( ($(date +%s) - touched) / 3600 ))
  reason="last touched ${hours}h ago"
  if (( hours >= idle_hours )); then verdict=clear; fi
}

# Sets worktrees to every worktree but the main checkout, which git lists first.
find_worktrees() {
  local listing
  listing=$(git -C "$repo" worktree list --porcelain 2>&1) || fail "git worktree list: $listing"
  worktrees=(${(f)"$(sed -n 's/^worktree //p' <<<"$listing")"})
  main=$worktrees[1]
  shift worktrees
}

# Sets builds to the build folders in the worktree $1, and size to their KB.
find_builds() {
  builds=()
  size=0
  [[ -f $1/apple/project.yml ]] || return 0
  local folder
  for folder in "$1/apple/build" "$1/apple/.build"; do
    if [[ -d $folder && ! -L $folder ]]; then builds+=("$folder"); fi
  done
  if (( $#builds )); then size=$(du -skc $builds 2>/dev/null | awk 'END { print $1 }'); fi
}

scheduled() { launchctl print gui/$UID/$label 2>/dev/null; }

show_status() {
  local job last total=0 worktree
  if job=$(scheduled); then
    print "Schedule:   on, every hour, clears after $(plutil -extract EnvironmentVariables.IDLE_HOURS raw "$plist")h idle"
    print "Last exit: $(sed -n 's/^[[:space:]]*last exit code =//p' <<<"$job" | head -1)"
  else
    print "Schedule:   off (scripts/clean-builds.sh start)"
  fi
  last=$(grep -E '  (checked|failed)' "$log" 2>/dev/null | tail -1) || true
  print -r -- "Last run:   ${last:-never}"
  print "Free space: $(free_space)"
  print "\nWith a ${idle_hours}h limit, a run now would:"
  find_worktrees
  for worktree in $worktrees; do
    find_builds "$worktree"
    (( $#builds )) || continue
    judge "$worktree"
    if [[ $verdict == clear ]]; then total=$(( total + size )); fi
    printf '  %-5s  %8s  %-34s %s\n' $verdict "$(gigabytes $size)" "${worktree:t}" "$reason"
  done
  print "  Total to clear: about $(gigabytes $total)"
}

clean() {
  local worktree checked=0 cleared=0 failed=0 total=0
  find_worktrees
  for worktree in $worktrees; do
    find_builds "$worktree"
    (( $#builds )) || continue
    checked=$(( checked + 1 ))
    judge "$worktree"
    [[ $verdict == clear ]] || continue
    # Reading the dates takes a few seconds; a build may have started since.
    [[ -z $(process_in "$worktree") ]] || continue
    if rm -rf -- $builds; then
      note "cleared $(gigabytes $size) from $worktree ($reason)"
      cleared=$(( cleared + 1 ))
      total=$(( total + size ))
    else
      note "could not clear $worktree"
      failed=$(( failed + 1 ))
    fi
  done
  note "checked $checked worktrees with builds, cleared $cleared, about $(gigabytes $total); $(free_space) free"
  tail -1 "$log"
  (( failed == 0 ))
}

start() {
  find_worktrees
  mkdir -p "${installed:h}" "${plist:h}" "${log:h}"
  if [[ $script != $installed ]]; then install -m 755 "$script" "$installed"; fi
  rm -f "$plist"
  plutil -create xml1 "$plist"
  plutil -insert Label -string $label "$plist"
  plutil -insert ProgramArguments -array "$plist"
  plutil -insert ProgramArguments.0 -string "$installed" "$plist"
  plutil -insert ProgramArguments.1 -string run "$plist"
  plutil -insert EnvironmentVariables -dictionary "$plist"
  plutil -insert EnvironmentVariables.CLEAN_BUILDS_REPO -string "$main" "$plist"
  plutil -insert EnvironmentVariables.IDLE_HOURS -string $idle_hours "$plist"
  plutil -insert StartInterval -integer 3600 "$plist"
  plutil -insert ProcessType -string Background "$plist"
  plutil -insert LowPriorityIO -bool true "$plist"
  plutil -insert StandardErrorPath -string "$log" "$plist"
  launchctl bootout gui/$UID/$label 2>/dev/null || true
  launchctl bootstrap gui/$UID "$plist"
  print "On: runs every hour, and clears worktrees idle for ${idle_hours}h. The first run is in an hour."
}

stop() {
  launchctl bootout gui/$UID/$label 2>/dev/null || true
  rm -f "$plist" "$installed"
  print "Off. The log stays at $log"
}

case ${1:-status} in
  status) show_status ;;
  run) clean ;;
  start) start ;;
  stop) stop ;;
  log) if [[ -f $log ]]; then tail -50 "$log"; else print "Nothing logged yet."; fi ;;
  *) print -u2 "usage: scripts/clean-builds.sh [status|run|start|stop|log]"; exit 2 ;;
esac
