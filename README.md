# SigmaAndSkibidi Fights

TSB (The Strongest Battlegrounds) auto-fight script with a humanized auto block and a self-learning fight brain, wrapped in a blackflash-style control panel.

Raw script:
https://raw.githubusercontent.com/amystery1213/tsb-auto-fight/main/sigmaandskibidifights.lua

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/amystery1213/tsb-auto-fight/main/sigmaandskibidifights.lua"))()
```

## Attribution and License

- **Auto Block: Original work by Ayer (@aristooey)**
- Source: https://gitlab.com/aristooey/open-source (M1AutoBlock)
- License: MIT License with Attribution Requirement (see [LICENSE](LICENSE))

The credit "Auto Block: Original work by Ayer (@aristooey)" is shown visibly inside the script on the Home tab (Credits card), on the Settings tab (License and Credits card), and in the sidebar. It is also kept in this README and in the repository LICENSE.

## Starting State

Every master toggle starts **OFF** when the script loads:

- Auto Fight master - OFF
- Auto Block master - OFF
- Training Mode - OFF
- Status HUD overlay - OFF

Sub-options (block triggers, capability toggles, humanization sliders, learning sliders) start at their tuned defaults and can be edited freely in the GUI. Nothing is pressed until you arm a master toggle with the GUI or the hotkeys.

## Controls

| Action | Default key | Notes |
| --- | --- | --- |
| Toggle Engine (Fight + Auto Block together) | `E` | Arms or disarms both masters, releases held keys when disarmed |
| Show / Hide GUI | `RightControl` | Hidden window leaves a draggable `S&S` chip that reopens it |
| Auto Block only | `B` | Toggles only the humanized auto block |

All three binds can be changed in Settings: click a keycap, press the new key, press `Escape` to cancel. `F`, `LeftShift`, `RightShift`, `Escape` and `Unknown` are reserved. A short post-capture lock keeps the main hotkeys from firing on the key that was just bound.

## What It Does

### Humanized Auto Block

Adapted from Ayer's open-source M1AutoBlock, rewritten to run inside this script with a human reaction layer on every block instead of a hard-coded instant response:

- Block triggers: M1 punches, dash attacks, consecutive punches, lethal whirlwind stream, binding cloth
- Behavior: facing check, counter M1 after block, auto rotate toward the attacker (`BodyGyro` or `Camera`)
- Humanization: reaction min/max window, slow-reaction chance and extra delay, miss chance, hold jitter, counter M1 delay window, per-attacker throttle, bounded pending reactions
- Every pending reaction is cancelled on stop/unload, and inputs are released
- Live stats: blocks, reactions, last reaction time and kind

### Self-Learning Fight Brain

Runs and trains indefinitely while enabled. There is no run, turn, or time limit.

- 16 executable plans covering approach, spacing, strafing, retreat, forward/back/side dashes, M1 chains, skills `1-4`, ultimate `R`, combos, and techs (dash-cancel, side-dash, block-cancel, jump tech)
- Contextual UCB1 bandit: contexts from distance bucket, enemy stunned, enemy blocking, and HP bucket
- Reward: damage dealt - 0.7 x damage taken + kill bonus - death penalty, one reward per executed plan
- Humanized pacing: APM governor, reaction delays, key hold jitter, occasional slips
- Style bias: Normal, Adaptive, Defensive, Aggressive
- Capability toggles: Skills, Combos, Techs, Dashes, Side Dashes, Auto Aim, plus Aggression, Dash Cooldown, Skill Cooldown
- Training Mode ON updates learned values after every fight; OFF keeps fighting with learned weights and freezes learning
- Persistence to `SigmaAndSkibidiFights/brain_v1.json` when the executor exposes `writefile` / `readfile`; safe no-op when file access is unavailable
- Live stats: fights, wins, losses, kills, deaths, damage dealt, average reward, context count, last plan, and a sorted plan score table (plays, mean, UCB, eligible dot)

### Targeting

- **Auto** (default): the brain fights whichever enemy is nearest, sticks to that target until it is down or gone, and uses `Q` for TSB dashes. Far-away enemies are chased on foot or with an engage dash before combat plans fire.
- **Target Selector**: a modal roster listing every other player currently in the server plus any non-player dummy (such as the training dummy). The local player is shown as `(you)` and cannot be selected.
- Selecting a roster row locks the brain onto that single player or dummy, ignores everyone else, and waits while the locked target is dead or missing. Selecting a target turns Auto off.
- Pressing the **Auto** button returns to nearest-enemy targeting and clears the lock. Auto and Target are mutually exclusive through `Fights.TargetMode`.
- The Main tab shows the live target, current mode chip, enemy count, active plan, and target status card in read-only form.

### Interface

Blackflash-style dark panel (920 x 600) with a 232 px sidebar and five tabs, built only with Roblox instances, `UDim2`, `Color3` and `TweenService`:

- **Home** - original blackflash Home layout: IN SERVER count, BLACK FLASH hero/profile banner with live auto block metrics (`REACTION`, `SLOW EXTRA`, `M1 DELAY`) and ping, SERVER CONTROL card with Rejoin Server and Server Hop, LIVE STATUS card, and CONTRIBUTORS credits card including the exact Ayer attribution row
- **Main** - one Auto Fight master switch, Target Selector button and Auto button, a read-only target status card, and a short usage note
- **Block** - master switch, block triggers, behavior toggles, rotation method, humanization switch and sliders, reset defaults
- **Brain** - training switch, learning sliders, live stats, plan scores scroll list, save brain, reset learning (two-click confirm)
- **Settings** - keybind capture rows, status HUD overlay switch, license and credits card, save brain, unload script (two-click confirm)

The window is draggable, scales down on small viewports, and the hidden `S&S` chip is draggable and remembers its saved position in `getgenv().sigmaandskibidifights_restore_pos`.

The SERVER CONTROL shortcuts use the executor HTTP API when present (`request`, `http_request`, or `game:HttpGet`) to look up a same-region server through RoValra with a Roblox public servers fallback, then teleport with `TeleportService:TeleportToPlaceInstance`. When HTTP or teleporting is unavailable they report a failure notice instead of erroring.

## Re-running and Unloading

- Re-running the script calls the previous `getgenv().sigmaandskibidifights_unload` first, stops any legacy `M1AutoBlock`, removes stale GUI instances, then builds fresh
- Public API is exposed at `getgenv().sigmaandskibidifights` (`version`, `name`, `config`, `humanize`, `world`, `input`, `autoblock`, `brain`, `gui`, `setEnabled`, `setAutoBlock`, `setTraining`, `setTargetMode`, `setAutoTarget`, `saveBrain`, `resetBrain`, `toggle`, `toggleAutoBlock`, `unload`)
- Unload stops every module, disconnects all GUI connections, releases all inputs, removes GUI and HUD, and clears the public globals

## Repository Layout

| Path | Purpose |
| --- | --- |
| `sigmaandskibidifights.lua` | Bundled single-file deliverable |
| `src/build_header.lua` | Shared header, services, config, defaults |
| `src/humanize.luau` | Reaction timing, hold time, jitter, APM governor |
| `src/world.luau` | TSB player/character/enemy perception |
| `src/input.luau` | Bounded key/mouse input with auto-release |
| `src/autoblock.luau` | Humanized auto block |
| `src/brain.luau` | Contextual UCB1 fight brain and executor |
| `src/gui.luau` | Blackflash-style control panel |
| `src/main.luau` | Wiring, hotkeys, public API, unload |
| `tools/build_ssf.py` | Bundles `src/` into `sigmaandskibidifights.lua` |
| `tools/check_ssf.py` | Luau compile and analyzer checks |
| `vendor/aristooey_autoblock.lua` | Upstream M1AutoBlock reference |
| `LICENSE` | MIT License with Attribution Requirement |

## Verification

The bundled `sigmaandskibidifights.lua` is checked as ASCII only, UTF-8 without BOM, LF line endings, no TODO/FIXME/placeholder markers, and passes:

- `luau-compile --binary` exit 0
- `luau-lsp analyze --platform=roblox` with Roblox definitions, default solver exit 0
- Same analyzer with `--flag:LuauSolverV2=True` exit 0

Rebuild and re-check locally:

```powershell
python .\tools\build_ssf.py
python .\tools\check_ssf.py build_header.lua humanize.luau world.luau input.luau autoblock.luau brain.luau gui.luau main.luau
```

## License

MIT License with Attribution Requirement. See [LICENSE](LICENSE).

- Auto Block: Original work by Ayer (@aristooey), https://gitlab.com/aristooey/open-source
- Humanization layer, fight brain, input layer, and GUI: original additions for SigmaAndSkibidi Fights, released under the same license terms.
