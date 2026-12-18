# Mystical Tree

Roblox creature-collection RPG. Design source of truth: `../Roblox_Creature_RPG_Claude_Package/`
(architecture: `02_Technical/Architecture.md`).

## First-time setup (Windows)
1. Install Rokit: https://github.com/rojo-rbx/rokit (run the installer, reopen the terminal).
2. In this folder: `rokit install` (installs Rojo, Wally, Selene, StyLua at the pinned versions).
3. `wally install` (creates `Packages/` and `ServerPackages/` once dependencies are added).
4. Install the Rojo plugin in Studio: `rojo plugin install`.
5. Open the **Mystical Tree [DEV]** place in Studio, run `rojo serve` here, click Connect in the Rojo plugin.

## Daily use
- `rojo serve` while working; code edits sync into Studio.
- Format: `stylua src tests` · Lint: `selene src tests` (CI runs both on every push).
- Tests: in Studio Run mode, command bar: `require(game.ServerStorage.Tests.TestRunner).runAll()`.

## Branches
`main` stable · `dev` integration · `feature/<name>` · `spike/<name>` (throwaway). Tag `m<N>-done` per milestone.

## Layout
- `src/shared` → ReplicatedStorage.Shared — Config (balance), Content (data), Logic (pure), Net, Util
- `src/server` → ServerScriptService.Server — the only server Script + `Systems/`
- `src/client` → StarterPlayerScripts.Client — the only LocalScript + `Controllers/`
- `tests` → ServerStorage.Tests — DEV-only specs
