#!/bin/sh
# The abort key's sweep (spec 6.1): signal what the cockpit tools started. Each registry file
# holds "<pid> <start time>"; only a process whose PID *and* start time still match is signalled,
# so a stale file can never hit an unrelated process that reused the number.
#   kill-registered.sh <dir> INT|KILL
dir=$1 sig=$2
for f in "$dir"/*.pid; do
  [ -f "$f" ] || continue
  read -r pid start <"$f" || { rm -f "$f"; continue; }
  case "$pid" in '' | *[!0-9]*) rm -f "$f"; continue ;; esac
  stat=$(cat "/proc/$pid/stat" 2>/dev/null) || { rm -f "$f"; continue; }   # already gone
  now=$(printf '%s\n' "${stat##*) }" | awk '{print $20}')
  if [ -n "$start" ] && [ "$now" = "$start" ]; then kill -"$sig" "$pid" 2>/dev/null; else rm -f "$f"; fi
done
[ "$sig" = KILL ] && rm -f "$dir"/*.pid
exit 0
