#!/bin/bash
# Checks which processes dev-cleanup.sh stops, with made-up processes. Nothing real is stopped.
#   bash test/dev-cleanup.test.sh
set -u
script=$(cd "$(dirname "$0")/.." && pwd)/mods/dev-cleanup/dev-cleanup.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home" KILLED="$tmp/killed"
mkdir -p "$HOME/Library/LaunchAgents"
echo "<string>$HOME/service/workerd</string>" > "$HOME/Library/LaunchAgents/service.plist"

# Stand-ins for the commands the script runs; an exported function wins over the real command.
ps() {
  if [[ "$*" == *comm=* && "$*" != *command=* ]]; then
    printf '%s\n' "903 1 /old/workerd" "904 1 /new/workerd" "905 1 $HOME/service/workerd"
    return
  fi
  printf '%s\n' \
    "901 1 05:00:00 node /app/node_modules/.bin/nuxt dev" \
    "902 901 05:00:00 /app/node_modules/workerd/bin/workerd serve" \
    "903 1 09:00:00 /old/workerd serve" \
    "904 1 00:05 /new/workerd serve" \
    "905 1 09:00:00 $HOME/service/workerd serve" \
    "906 1 00:30 node /other/node_modules/.bin/vite dev"
}
kill() { for a in "$@"; do [[ "$a" == -* ]] || echo "$a" >> "$KILLED"; done; }
lsof() { :; }
sleep() { :; }
export -f ps kill lsof sleep

count=$(/bin/bash "$script")
stopped=$(sort -u "$KILLED" | paste -sd' ' -)
if [ "$count" = 2 ] && [ "$stopped" = "901 902 903" ]; then
  echo "ok: stops the old server, its child and the old leftover; keeps the new ones and the service"
else
  echo "FAILED: count $count (expected 2), stopped '$stopped' (expected '901 902 903')"
  exit 1
fi
