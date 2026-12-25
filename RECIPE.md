# dev-cleanup

One row at the bottom of the sidebar that counts forgotten dev servers and leftover processes, and stops them in two clicks. The person sees how many there are at a glance and frees up memory without opening a terminal.

![dev-cleanup](preview.png)

## What you see

- One row, 28px high, inside a 36px block with 8px side padding and 8px at the bottom, on the theme's `chrome` background.
- A 14px archive icon (tinted with the text color), 9px gap, then the label in 13px.
- Labels:
  - nothing to clean: "Dev processes: nothing to clean", in `dim`;
  - something to clean: "Clean up dev processes (N)", in `muted`;
  - after the first click: "Click again: stop N", in `foreground`;
  - while it works: "Cleaning up…".
- Hover: `hover` background and `foreground` text.
- Narrower than 160px (the sidebar rail): only the icon, centered in a 32px square, with the label as its tooltip.

## How it behaves

- On start and every 60 seconds it runs `dev-cleanup.sh --count` and shows the number.
- Click with N = 0: counts again.
- First click with N > 0: arms the row ("Click again") and recounts so the number is current.
- Second click: runs `dev-cleanup.sh` (60 s timeout), shows a success toast "Stopped N dev servers and leftover processes.", then counts again.
- Command palette entry "Clean up dev processes" sends `dev-cleanup.run`, which acts as a click.
- No agent statuses: the row doesn't follow agents.

## Built from

- `mods/dev-cleanup/main.js`: a `View` using `exec`, `notify`, `nextCommand`, `appHome`, `layout`, `theme`, `checking` from `herdr`; `svg` from `gpui-kit`; `h_flex`, `v_flex` from `gpui-base`. The rail check reads the `sidebar` node's `size.px` from `layout()`.
- `mods/dev-cleanup/mod.json`: `"place": "none"` plus the palette entry. A layout places it as a block (`"content": { "mod": "dev-cleanup" }`, 36px).
- `mods/dev-cleanup/dev-cleanup.sh` (bash, run as `/bin/bash <path>` so no execute bit is needed):
  - Reads `ps -Ao pid=,ppid=,etime=,command=` once and builds the process tree in awk.
  - Targets, all older than `MIN_AGE` (3600 s):
    1. Processes whose command matches `(nuxt|nuxi|vite|next|astro|wrangler)… dev` and whose parent doesn't; walks up through pnpm, corepack, npm, yarn or bun wrappers; takes the whole subtree.
    2. Processes with parent 1 that are workerd or esbuild, nuxt/vite/wrangler code from `node_modules`, `mcp-server-*`, `.output/server/index.mjs`, or `vite|astro|hyperframes preview`.
  - Skips a target when its tree's commands or its working folder match a path from `~/Library/LaunchAgents/*.plist` or `~/.config/systemd/user/*.service` (under `$HOME`, not `$HOME` or `~/Library` itself), or `KEEP`.
  - `--count`, `--list` (pid, hours, folder, command), or no argument: `kill` all tree pids, wait 2 s, `kill -9` those same pids. It never kills anything outside the targets, so `MIN_AGE`, services and `KEEP` always hold. Prints the number of targets.
- Art: `archive.svg` (Lucide archive, 24×24, stroke `currentColor`).

## Watch out

- `nextCommand()` resolves to a plain string (`"run"`), not an object.
- Don't wrap the row's `.child(...)` chain in an extra parenthesis: a broken save keeps the old build running and only shows in `herdr-app status`.
- `etime` comes as `[[dd-]hh:]mm:ss`; parse all three shapes.
- Background services restart what you stop, so they must be skipped; matching by working folder catches services whose command is a relative path like `node .output/server/index.mjs`.
- Memory per process from `ps` is meaningless on macOS (compressed memory reports a few MB for a full Nuxt server), so the mod shows counts, not megabytes.
- Two clicks, always. The mod never stops anything on its own.

## Done when

- With nothing old running, the row reads "Dev processes: nothing to clean" in `dim`.
- A `vite dev` started more than an hour ago shows up in `--list` and in the count; one started a minute ago doesn't.
- Two clicks stop that server and its workerd/esbuild children, a toast appears, and the count goes back to 0.
- A server listed in a LaunchAgent plist is never counted.
- On the rail only the icon shows, with the label as tooltip.
- `herdr-app check` passes and `herdr-app status` shows no errors for `dev-cleanup`.
