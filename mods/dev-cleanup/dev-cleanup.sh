#!/bin/bash
# dev-cleanup: free up your machine by stopping dev servers you forgot and processes left behind.
#
# What it stops (only what has run longer than MIN_AGE):
#   1. Dev servers (nuxt, vite, next, astro, wrangler `dev`) with everything under them
#      (workerd, esbuild, node workers) and the pnpm/npm/yarn/bun wrapper above them.
#   2. Leftovers with no parent (parent = 1): workerd, esbuild, nuxt/vite workers,
#      MCP servers of closed sessions, previews (.output/server/index.mjs, `preview`).
# What it keeps: anything a background service of yours runs (~/Library/LaunchAgents on macOS,
# ~/.config/systemd/user on Linux), plus paths matching KEEP below.
#
#   dev-cleanup.sh           stop them, print how many
#   dev-cleanup.sh --count   print how many there are
#   dev-cleanup.sh --list    show them (pid, age in hours, folder, command)
#
# Part of the dev-cleanup mod for Herdr: https://github.com/mondayrunner/herdr-dev-cleanup
set -u

MIN_AGE=3600   # seconds; a server you started within the last hour is probably still in use
KEEP=''        # extra regex of paths to never stop, e.g. '/work/api|/work/docs'

# Paths that your background services use, as one regex.
services() {
  {
    grep -ho "<string>$HOME/[^<]*</string>" "$HOME"/Library/LaunchAgents/*.plist 2>/dev/null \
      | sed 's|<string>||; s|</string>||'
    grep -hoE "$HOME/[^ \"']+" "$HOME"/.config/systemd/user/*.service 2>/dev/null
  } | grep -vE "^$HOME/?$|^$HOME/Library(/|$)" | sort -u \
    | sed 's/[.[\*^$()+?{}|]/\\&/g' | paste -sd'|' -
}

folder_of() {
  if [ -e "/proc/$1/cwd" ]; then readlink "/proc/$1/cwd"
  else lsof -a -d cwd -p "$1" -Fn 2>/dev/null | sed -n 's/^n//p'; fi
}

# Candidates: "<pid>\t<seconds>\t<pids of the whole tree, comma separated>\t<text of the tree>"
candidates() {
  ps -Ao pid=,ppid=,etime=,command= | awk -v min="$MIN_AGE" '
    function sec(t,   d, p, n) {
      d = 0
      if (index(t, "-")) { split(t, p, "-"); d = p[1]; t = p[2] }
      n = split(t, p, ":")
      if (n == 3) return d*86400 + p[1]*3600 + p[2]*60 + p[3]
      return d*86400 + p[1]*60 + p[2]
    }
    {
      pid = $1; ppid[pid] = $2; secs[pid] = sec($3)
      cmd = $0; sub(/^ *[0-9]+ +[0-9]+ +[^ ]+ +/, "", cmd); c[pid] = cmd
      kids[$2] = kids[$2] " " pid
    }
    function isdev(p) { return c[p] ~ /(nuxt|nuxi|vite|next|astro|wrangler)[^ ]* +dev( |$)/ }
    # The package manager that started the server goes too, or it stays behind on its own.
    function wrapper(p) { return p != 1 && c[p] ~ /(pnpm|corepack|npm|yarn|bunx?)( |\/|$)/ && !isdev(p) }
    function leftover(p,   w) {
      if (ppid[p] != 1) return 0
      split(c[p], w, " ")
      if (w[1] ~ /\/(workerd|esbuild)$/) return 1
      return c[p] ~ /mcp-server-|node_modules\/.*(@nuxt\/cli|nuxt\/bin|vite\/bin|wrangler)|\.output\/server\/index\.mjs|(vite|astro|hyperframes) preview/
    }
    function tree(p,   k, n, i, out) {
      out = p; text = text " " c[p]
      n = split(kids[p], k, " ")
      for (i = 1; i <= n; i++) out = out "," tree(k[i])
      return out
    }
    END {
      for (p in c) {
        if (secs[p] < min) continue
        if (isdev(p) && !isdev(ppid[p])) {
          top = p; while (wrapper(ppid[top])) top = ppid[top]
        } else if (leftover(p)) {
          top = p
        } else continue
        text = ""; t = tree(top)
        gsub(/[\t\n]/, " ", text)
        print p "\t" secs[p] "\t" t "\t" text
      }
    }'
}

# Drop whatever belongs to a service or to KEEP (by command or by folder).
targets() {
  local re; re=$(services)
  [ -n "$KEEP" ] && re="${re:+$re|}$KEEP"
  candidates | while IFS=$'\t' read -r pid s tree text; do
    if [ -n "$re" ]; then
      echo "$text" | grep -Eq "$re" && continue
      folder_of "$pid" | grep -Eq "^($re)(/|$)" && continue
    fi
    printf "%s\t%s\t%s\n" "$pid" "$s" "$tree"
  done
}

case "${1:-}" in
  --count) targets | grep -c . ; exit 0 ;;
  --list)
    targets | while IFS=$'\t' read -r pid s tree; do
      dir=$(folder_of "$pid" | sed "s|^$HOME|~|")
      what=$(ps -o command= -p "$pid" | cut -c1-70 | sed "s|$HOME|~|")
      printf "%7s  %4sh  %-45s  %s\n" "$pid" "$((s / 3600))" "${dir:-?}" "$what"
    done
    exit 0 ;;
  "") ;;
  *) echo "Unknown option: $1 (use --count or --list)"; exit 2 ;;
esac

list=$(targets)
[ -z "$list" ] && { echo "0"; exit 0; }
n=$(echo "$list" | grep -c .)
pids=$(echo "$list" | cut -f3 | tr ',\n' '  ')
kill $pids 2>/dev/null
sleep 2
kill -9 $pids 2>/dev/null
# Anything that is still left without a parent goes too.
rest=$(ps -Ao pid=,ppid=,comm= | awk '$2 == 1 && ($3 ~ /\/workerd$/ || $3 ~ /\/esbuild$/) { print $1 }')
[ -n "$rest" ] && kill -9 $rest 2>/dev/null
echo "$n"
