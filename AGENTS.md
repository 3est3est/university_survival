# AGENTS.md

Guidance for AI coding agents (OpenCode, Claude Code, Codex, Antigravity, …)
working in this repository.

## What this project is

A Roblox game built with **Rojo** (code) + **pesde** (Luau packages) + **Rokit**
(toolchain). The map/models/lighting live in **Roblox Studio**; the code lives
here and is synced into Studio by Rojo.

## Source of truth

| Content | Lives in | Edited with |
| --- | --- | --- |
| Luau code | `src/` in this repo | editor / agent |
| Map, models, lighting | the Studio place (Team Create) | Studio |
| Luau packages | `roblox_packages/` (generated) | `pesde` |

Never move map content into `src/` "temporarily". Never paste the whole place
into the repo.

## Commands

```bash
rokit install        # install pinned toolchain (rojo, stylua, selene, luau-lsp, lune)
pesde install        # install Luau packages into roblox_packages/
rojo serve           # live-sync src/ into Studio (plugin -> Connect)
rojo build -o place.rbxlx   # build place from project (no map!)
selene src           # lint
stylua src           # format
lune run .pesde/scripts/sourcemap_generator.luau > sourcemap.json
```

Run `selene src` and `stylua --check src` before declaring work done.

## Layout

```
src/client/   -> StarterPlayer.StarterPlayerScripts.Client   (.client.luau)
src/server/   -> ServerScriptService.Server                  (.server.luau)
src/shared/   -> ReplicatedStorage.Shared                    (.luau)
roblox_packages/ -> ReplicatedStorage.Packages               (generated, do not edit)
```

Mapping is defined in `default.project.json`. Anything not listed there is
**not** managed by Rojo.

## Rojo rules

- Files under `src/` are the source of truth. Do not edit those instances in
  Studio and expect the change to persist — Rojo overwrites them on next sync.
- `Workspace`, `Lighting`, and other services not declared in
  `default.project.json` are Studio-owned. Leave the geometry alone unless the
  task is explicitly about the map.
- Do not edit `roblox_packages/`, `luau_packages/`, `lune_packages/`,
  `.pesde/`, or `sourcemap.json`. They are generated.
- `default.project.json` changes affect every teammate's Studio; keep them
  minimal and explain them in the commit message.

## Luau conventions

- Tabs for indentation, 100 column limit, double quotes (StyLua config).
- Prefer `--!strict` for new modules.
- Shared modules are required through `ReplicatedStorage.Shared`:

  ```lua
  local Shared = ReplicatedStorage:WaitForChild("Shared")
  local Hello = require(Shared.Hello)
  ```

- Server-authoritative: validate every RemoteEvent argument on the server.
- No API keys, webhooks, tokens, or personal UserIds in scripts. Use Roblox
  experience secrets / server-side config instead.

## Skills

Roblox skills live in `~/.agents/skills` and are installed for OpenCode,
Claude Code, Codex, and Antigravity. Before implementing a Roblox task, load
the matching `roblox-*` skill (for example `roblox-networking` for remotes,
`roblox-datastores` for saving, `roblox-ui` for interfaces,
`roblox-tooling` for Rojo/pesde/CI). Do not answer Roblox API questions from
memory when a matching skill exists.

## Git

- Commit messages: short imperative subject, body only when needed.
- Do not commit generated folders, `.rbxl` lock files, `sourcemap.json`, or
  secrets.
- The place file is not tracked; ask before adding large binaries.
- Team workflow: one collaborator runs `rojo serve` at a time. Multiple
  simultaneous Rojo connections to the same Team Create place will fight over
  the same instances.
