#!/usr/bin/env bash
# Runs Codex tasks one at a time, in number order.
# A task is team/tasks/NNN-name.md whose first line is "Status: ready".
# The runner marks it "running", then "done" or "failed", and saves the report in team/reports/NNN.md.
# It polls for new ready tasks and exits after IDLE_LIMIT seconds with nothing to do.
set -u
cd "$(dirname "$0")/.."
MODEL="${CODEX_MODEL:-gpt-6.2-sol}"
POLL="${POLL:-120}"
IDLE_LIMIT="${IDLE_LIMIT:-28800}"
mkdir -p team/reports
idle=0
while :; do
  task=$(grep -l -m1 '^Status: ready' team/tasks/*.md 2>/dev/null | sort | head -n1)
  if [ -z "$task" ]; then
    [ "$idle" -ge "$IDLE_LIMIT" ] && { echo "$(date -Is) idle limit reached, exiting"; exit 0; }
    sleep "$POLL"; idle=$((idle + POLL)); continue
  fi
  idle=0
  id=$(basename "$task" | cut -d- -f1)
  sed -i '1s/^Status: ready/Status: running/' "$task"
  echo "$(date -Is) start $task"
  echo "- $(date -I): Codex started task $id." >> team/BOARD.md
  if codex exec -C "$PWD" -m "$MODEL" -c model_reasoning_effort=high --approve-for-me -o "team/reports/$id.md" \
       "Read TEAM.md, then do the task in $task exactly. Write your final report as your last message." \
       < /dev/null > "team/reports/$id.log" 2>&1; then
    sed -i '1s/^Status: running/Status: done/' "$task"; result=done
  else
    sed -i '1s/^Status: running/Status: failed/' "$task"; result=failed
  fi
  echo "- $(date -I): Codex finished task $id: $result. Report: team/reports/$id.md" >> team/BOARD.md
  echo "$(date -Is) $result $task"
done
