# dev-cleanup for Herdr

![Clean up dev processes (4)](preview.png)

A button at the bottom of your [Herdr](https://herdr.dev) sidebar that frees up your machine. It stops the dev servers you forgot about and the processes they left behind. Click once to see how many there are, click again to stop them.

## What it stops

Only what has been running for more than an hour. A server you started within the last hour is probably one you're still using.

- **Dev servers:** `nuxt dev`, `vite dev`, `next dev`, `astro dev` and `wrangler dev`, with everything under them (workerd, esbuild, node workers) and the pnpm, npm, yarn or bun process that started them.
- **Leftovers without a parent:** workerd and esbuild, Nuxt and Vite workers whose server is gone, MCP servers of closed agent sessions, and previews such as `.output/server/index.mjs` and `vite preview`.

## What it leaves alone

- Anything your background services run: every path in `~/Library/LaunchAgents` on macOS and `~/.config/systemd/user` on Linux. Those are meant to run, and their service would restart them anyway.
- Paths you add to `KEEP` at the top of `dev-cleanup.sh`.

See for yourself before you click:

```sh
bash ~/.config/herdr-app/mods/dev-cleanup/dev-cleanup.sh --list
```

## Install

Ask your agent in Herdr: "add the mod herdr.dev/mods/mondayrunner/dev-cleanup". Or by hand:

```sh
git clone https://github.com/mondayrunner/herdr-dev-cleanup /tmp/herdr-dev-cleanup
cp -R /tmp/herdr-dev-cleanup/mods/dev-cleanup ~/.config/herdr-app/mods/
```

Then put it in your layout, under your sidebar's lists:

```json
{ "id": "sidebar-cleanup", "type": "block", "size": { "px": 36 }, "content": { "mod": "dev-cleanup" } }
```

The command palette has it too: **Clean up dev processes** (run it twice to confirm).

## Settings

At the top of `mods/dev-cleanup/dev-cleanup.sh`:

| Setting | Default | What it does |
|---|---|---|
| `MIN_AGE` | `3600` | Seconds a process must have run before it counts. |
| `KEEP` | empty | Extra regex of paths never to stop, for example `'/work/api\|/work/docs'`. |

## Good to know

- It runs `ps`, `lsof` and `kill` on your own machine, as you. It never touches other users' processes and never uses `sudo`.
- It counts once a minute. `ps` is cheap.
- macOS and Linux. Not Windows.

MIT license.
