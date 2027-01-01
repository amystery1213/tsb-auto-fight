# SigmaAndSkibidi Fights

TSB (The Strongest Battlegrounds) auto-fight script with a humanized auto block and a self-learning fight brain, wrapped in a dark Fights control panel.

Raw script:
https://raw.githubusercontent.com/amystery1213/tsb-auto-fight/main/sigmaandskibidifights.lua

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/amystery1213/tsb-auto-fight/main/sigmaandskibidifights.lua"))()
```

## Attribution and License

- **Auto Block: Original work by Ayer (@aristooey)**
- Source: https://gitlab.com/aristooey/open-source (M1AutoBlock)
- License: MIT License with Attribution Requirement (see [LICENSE](LICENSE))

The exact credit "Auto Block: Original work by Ayer (@aristooey)" is shown visibly inside the script on the Home tab (Credits card), on the Settings tab (License and Credits card and footer), in the sidebar footer, and in this README and the repository LICENSE.

## Starting State

Every master toggle starts **OFF** when the script loads:

- Auto Fight master - OFF
- Auto Block master - OFF
- Training Mode - OFF
- Learn From Me input recorder - OFF
- Status HUD overlay - OFF

Sub-options (block triggers, humanization sliders, learning sliders, training focus) start at their tuned defaults and can be edited freely in the GUI. Fight capability toggles, style, aggression, and cooldowns are CONFIG.Fights fields changed through the exposed config/API rather than a GUI tab. Nothing is pressed until you arm a master toggle with the GUI or the hotkeys.

Extras behavior defaults (not masters): Auto Save Config ON, Opponent Adaptation ON, Keybind Guard ON, Auto Recover OFF, Rejoin After Recovery OFF, Auto Wake OFF, Combo Practice OFF, profile Custom. The Awakening sub-toggle (`Fights.UseUltimate`) starts **OFF** too: Awakening Mode `Auto`, health threshold `0.40`, far distance `15`. Persistent config, profiles, and brain imports can never arm any master toggle. A saved v3 config keeps the Awakening sub-toggle choice, while profile presets always start with `UseUltimate` OFF.

## Controls

| Action | Default key | Notes |
| --- | --- | --- |
| Toggle Engine (Fight + Auto Block together) | `E` | Arms or disarms both masters, releases held keys when disarmed |
| Show / Hide GUI | `RightControl` | Hidden window leaves a draggable `S&S` chip that reopens it |
| Auto Block only | `B` | Toggles only the humanized auto block |

All three binds can be changed in Settings: click a keycap, press the new key, press `Escape` to cancel. `F`, `LeftShift`, `RightShift`, `Escape` and `Unknown` are reserved. A short post-capture lock keeps the main hotkeys from firing on the key that was just bound. The Extras tab reports invalid or duplicate binds and fixes conflicts by reverting the conflicting bind to its default (or leaving it unbound if the default is already used).

## What It Does

**v1.9.0** is a from-scratch rewrite of the fight brain (`SSF.Brain`) for the Saitama / Strongest Hero kit, replacing the old bandit/coroutine runner with a frame-driven state machine and a small tick-based program VM. Every plan is a short list of operations (`m1`, `skill`, `skill_if`, `skill_any`, `wait`, `after_dash`, `guard`, `chase`, `downslam`, `side_to`, `side_evade`, `forward_dash`, `hook`) that runs against a hard deadline and cancels cleanly on target loss, stun, disarm, or selection-token change. 22 plans cover guard utilities, 3-hit M1 chains, Saitama skill routes, tech routes (`hook_dash`, `downslam_cp`), the block-punish chain (`punish_chain`), and the wake-up punish (`wake_punish`).

The neutral loop runs every Heartbeat: it never presses `F` itself, opens a short crit window when Auto Block reports an event, side-evades incoming dash threats, punishes stunned and waking enemies, pokes blocked enemies with `shove_first` / `shove_poke` / `hook_dash` / `normal_punch_poke`, tracks wake-up dashes with `tryTrackDash`, and otherwise orbits around 6.2 studs while flipping strafe direction every 0.28-0.75 s. The full decision order and engine timings are specified in `src/SPEC.md`.

The Awakening state machine from v1.8.0 is kept, rewritten as a phase state machine without coroutines. `ultTick` scans LocalPlayer Backpack/Character tools and boolean attributes (`awaken`, `seriousmode`) every 0.035 s and taps `G` while the awakening is ready (re-checking the 0.30 s tap window and pulsing `G` every 0.42-0.55 s while waiting). The `UseUltimate` sub-toggle defaults OFF (it is not a master toggle and persisted config or profiles never enable it). Modes are:

- **Auto** (default): picks **Recover** while health is at or below `Fights.UltimateHealth` (0.40) and **Counter** otherwise. The decision applies both before and after the awakening activates.
- **Recover**: retreats to `Fights.UltimateFarMin` (15 studs) for up to 1.85 s, then casts **Serious Punch** (key `3`) on the farthest enemy in range; **Table Flip** (key `2`) is the fallback when Serious Punch is unavailable or nobody is far enough. It recasts once at +0.38 s and rides the cast until +10.6 s.
- **Counter**: builds awakening meter with fast plans while keeping skill plans off so key `1` is never mistaken for Normal Punch. Once awakened it arms **Death Counter**, suppresses Auto Block's own `F` and rotation through `AutoBlock.onIncoming`, and taps key `1` once when Auto Block reports an incoming attack animation (delay clamped to 0.0-0.25 s). It then holds a 10.75 s stance, watches for the capture, taps `R` to **Spare** when the captured victim is not the target (up to 6 taps, 1.9 s window, at least 0.18 s apart, confirming freedom after 0.55 s), and hard-ends at +24 s.
- Awakening casts bypass the APM governor, lock the script's aim, and expose live counts through `Brain.getStats()` (`ultEnabled`, `ultMode`, `ultActive`, `ultEngaged`, `ultPhase`, `ultStrongCount`, `ultReadyHint`, `ultCasts`, `ultPunches`, `ultFlips`, `ultCounters`, `ultSpares`, `ultFinishes`, `ultOutcome`); control is `api.setUltimate(enabled?, mode?)` / `Brain.setUltimate(enabled?, mode?)`.

### Humanized Auto Block

Adapted from Ayer's open-source M1AutoBlock, rewritten to run inside this script with a human reaction layer on every block instead of a hard-coded instant response:

- Block triggers: M1 punches, dash attacks, consecutive punches
- Behavior: facing check, counter M1 after block, auto rotate toward the attacker (`BodyGyro` or `Camera`)
- Humanization: reaction min/max window (default 0.04-0.07 s), slow-reaction chance and extra delay (2% chance, up to 0.05 s extra), miss chance (default 0), hold jitter (0.02 s), counter M1 delay window (0.03-0.07 s), per-attacker throttle, bounded pending reactions
- Every pending reaction is cancelled on stop/unload, and inputs are released
- Live stats: blocks, reactions, last reaction time and kind

### Self-Learning Fight Brain

Runs and trains indefinitely while enabled. There is no run, turn, or time limit.

- **Program VM**: every plan is a list of ops executed by `stepProg` on Heartbeat (and on RenderStepped while a program is active): `m1`, `skill`, `skill_if`, `skill_any`, `wait`, `after_dash`, `guard`, `chase`, `downslam`, `side_to`, `side_evade`, `forward_dash`, `hook`. An op returns `"done"`, `"abort"` or seconds to wait; the VM makes up to 8 op transitions per call, clears its scratch memory on each completed op, cancels the program at its `maxTime` deadline or when its selection token no longer matches, and cancels cleanly when Fights is disarmed.
- **22 plans** for Saitama / Strongest Hero: utility `strafe_guard`, `retreat_guard`, `bait_guard`; dashes `forward_dash`, `side_catch`, `side_evade`, `hook_dash`; combos `m1_chain_3`, `m1_3_normal`, `m1_2_cp_m1_np`, `cp_uppercut_normal`, `uppercut_normal`, `m1_3_shove`, `m1_3_cp`, `downslam_cp`, `uppercut_catch_shove`, `punish_chain`, `wake_punish`; pokes/starters `shove_first`, `shove_poke`, `normal_punch_poke`, `consecutive_punches`. `hook_dash` and `downslam_cp` are tech plans; no plan presses `F`, and M1 chains are capped at 3 hits so the 4th-M1 knockback is not spent.
- **Eligibility**: capability toggles (`UseSkills`, `UseCombos`, `UseTechs`, `UseDashes`, `UseSideDashes`), per-slot cooldown readiness, range, optional pressure requirement, and the awakening lockout for skill/combo/tech plans while counter mode is building meter (`buildBias`). `UseCombos` gates combo-role plans (`needsCombos`).
- **Decision order** (`neutral`, every Heartbeat): a running program or engaged awakening returns first; dead or stunned self stops movement; a target signature change clears sticky/lock; a missing target stops movement. Then: crit window -> threat response -> stunned-enemy combo -> wake window (`wake_punish` inside 14 studs) -> blocked-enemy pokes inside `STRIKE_RANGE + 0.35` -> evasive window (`tryTrackDash`) -> unblocked combo inside `STRIKE_RANGE` -> `tryTrackDash` (`hook_dash`, `side_catch`, `forward_dash`) -> utility plan -> orbit at 6.2 studs with a random strafe flip every 0.28-0.75 s.
- **Block and threat reaction**: the brain never blocks itself; Auto Block owns `F`, and `Brain` installs `AutoBlock.onBlocked` / `onIncoming` callbacks at start. A blocked incoming attack opens a 0.26-0.35 s crit window (`punish_chain` when Normal Punch, Consecutive Punches or Shove is ready, else `m1_chain_3` inside `STRIKE_RANGE`, or `wake_punish` inside `STRIKE_RANGE + 5`); the window closes 0.10-0.16 s after a held block releases. Incoming dash threats (`threatAtMe`: Auto Block dash intel within 0.28 s, decisions inside within 0.24 s, or a fast dash closing inside 11 studs) trigger `side_evade` when the enemy is dashing, block is not held and the Side dash is ready; otherwise movement stops. A stun ending opens a 0.55 s wake window, and a wake-up dash opens a 0.32 s evasive window.
- **Strike and skill engine**: every M1 aligns root and camera, gates on range without walking, clicks once, watches target health for a real hit, and settles for the learned `m1Gap` (clamped 0.30-0.65 s) or 0.37-0.42 s before the next click. Click holds are 0.032-0.052 s, hit timeouts `min(0.24, max(0.14, gap * 0.55))`, retry backoff 0.04-0.06 s plus 0.04 s per attempt, up to 2 retries, and a whiff resets the next-strike timer. Skills use the real key data: Normal Punch (`1`, 20 s, +0.65 range), Consecutive Punches (`2`, 15 s, +0.55), Shove (`3`, 10 s, +0.55), Uppercut (`4`, 20 s, +0.60), each with its own hold, timeout and follow-up wait.
- **Dash engine**: `Q` presses poll direction during a 0.03-0.05 s lead, re-check range, tap for 0.032-0.05 s, then verify by speed (`>= 42` or `JustForwardDashed` for Forward, `>= 35` or 1.5 studs moved for Side) within 0.26 s / 0.10 s before recording the cooldown; a failed press backs off 0.35 s. `forward_dash` starts from 12 studs, steers with a 0.11 s velocity lead, rides up to 0.42 s and breaks at 5.2 studs (or after passing inside 8.5 studs), then follows with an in-range M1, Normal Punch if blocked, or a second M1. `side_catch` homes to 4.6 studs; `hook_dash` side-dashes toward the enemy's back point (`enemyPos - enemyLook * 2.2`) and orbits while re-aligning until the enemy's look is more than ~104 degrees off the player, then M1s; `downslam` syncs its Space tap to the next M1 timer and follows with an M1 at +0.9 range.
- **Aiming**: `aimTick` runs on RenderStepped, leads velocity by 0.04 s (0.05 s while a plan focuses), turns the root at 13 rad/s (20 focused) and the camera at 11 rad/s (16 focused) through `World.rotateCameraToward`, and skips while stunned, dead, under an awakening lock, or engaged; Auto Block rotation is left alone during blocks.
- **Learning**: reward = `dealt - 0.5 * taken + 4 * kills - 3 * deaths`, settled once per plan after the 1.35 s tail window (max 8 trail entries) when the plan dealt/took damage, scored a kill/death, or was an attempted aggressive plan. Reward stats update regardless of Training Mode; learned values are written only while Training Mode is ON, into one global table `learned.contexts.global[planId] = { n, mean }` (running mean, n capped at 1e8, mean at +/-1e5). There is no context ladder in v1.9.0.
- **Selection weights**: `pickCombo` uses `COMBO_WEIGHTS` (`cp_uppercut_normal` and `m1_2_cp_m1_np` 1.15, `m1_3_normal` and `m1_3_cp` 1.0, `m1_3_shove` 0.9, `downslam_cp` 0.85, `uppercut_normal` 0.8, `m1_chain_3` 0.6); with Training ON, a plan with at least 3 recorded plays gets `clamp(mean / 40, -0.45, 0.45)` added. Combo weights add `learnBonus` (Learn From Me pattern bonus scaled by `PatternWeight`) and `adaptBonus` (opponent adaptation, clamped +/-0.6); utility weights add `adaptBonus`. `getPlanScores` also reports a display-only UCB value computed from `Exploration`; it does not drive selection.
- **Persistence**: saves to `SigmaAndSkibidiFights/brain_v3.json` (`version = 2`, `contexts`, `stats`), reads legacy `brain_v2.json` when v3 is missing, and no-ops safely without file access. Policy sharing uses the `ssf-brain-policy` version 1 wrapper around a version 2 payload, merges by count-weighted mean or replaces, sanitizes up to 256 contexts and 24-char keys, and rejects nonempty context tables that sanitize to zero entries. Export deep-copies contexts.
- **Learn From Me and training focus**: when `LearnFromMe` is on (or the recorder is enabled), the brain uses recorded median timings for `m1Gap`, `jumpToM1` and per-skill follow-up waits (`shoveToM1`, `downslamCp`, `cpToM1`, `cpToUpper`, `upperNormal`, `upperCatch`), and adds `Recorder.planBonus` to matching combo plans. Training Focus (`LearnEverything` false) limits selection to the 7 categories in `TrainTypes` (`sideDashes`, `dashes`, `combos`, `normalPunch`, `consecutivePunches`, `shove`, `uppercut`) across 19 non-utility plans and falls back to utility plans only when nothing focused is eligible.
- **Practice**: Combo Practice forces `Extras.practiceTarget()` whenever that target is eligible, ahead of Training Focus, and falls back to a utility plan otherwise; the 12 practice targets match the plan ids in `PRACTICE_LIST`.
- **Humanized pacing and capability config**: the APM governor (`APMLimit` 480 default), reaction delays, key hold jitter and slips drive input timing; `AutoAim`, `Moveset`, `Exploration`, `SaveEvery`, `Humanize`, `LearnFromMe`, `LearnEverything` and `TrainTypes` are consumed. Legacy config fields `Style`, `Aggression`, `HumanAim`, `GuardApproach` and `LearningRate` remain in config/GUI/API but do not steer plan selection in v1.9.0.
- **Stats**: `Brain.getStats()` reports fights, wins, losses, kills, deaths, damage, average reward, active plan/role, target info, enemies, busy state, awakening counters and more; `Brain.getPlanScores()` returns `{ id, name, plays, mean, ucb, eligible }` for all 22 plans; `Brain.onUpdate` refreshes the GUI every 0.52 s.

### Learn From Me Recorder

- Switch on the right half of the Brain tab card. When enabled and Auto Fight is not running, it listens to your manual inputs: `W A S D Q F Space 1 2 3 4 G R` and Left Mouse Button
- Ignores GUI typing, captured keybind prompts, game-processed input, and keys/mouse events sent by the script itself, so it never learns from synthetic input
- Stores timestamped press/release events (up to 4000, oldest 25% dropped when full) and autosaves to `SigmaAndSkibidiFights/input_v1.json` every 2.5 s and on stop/unload
- Mines recorded sequences into plan counts and median timings (`m1Gap`, `jumpToM1`, `cpToM1`, `cpToUpper`, `upperNormal`, `shoveToM1`, `downslamCp`, `upperCatch`): M1 x3, M1 x4, 3M1 > Normal Punch, 3M1 > Consecutive Punches, 2M1 > CP > M1 > Normal Punch, CP > Uppercut > Normal Punch, Uppercut > Normal Punch, 3M1 > Shove (and Shove > M1), Downslam > Consecutive Punches, Uppercut > side dash catch > Shove, Normal Punch poke, Consecutive Punches, forward dash and side catch/evade. M1 runs split at 0.9 s; a downslam is detected at the 4th-in-chain M1 when it follows a short Space tap with no S hold; dash direction classifies forward versus side (and side catch after a recent action versus side evade)
- Feeds the brain through `Recorder.planBonus` scaled by `Brain.PatternWeight` (0.45 default), filtered by Training Focus and applied when `Brain.LearnFromMe` is true or the recorder itself is enabled; requires `MinSamples` (2 default) occurrences before a pattern counts
- Brain tab shows recorder state (`OFF`, `REC`, `PAUSED` during fights) and a live inputs/patterns hint; `CLEAR MY INPUTS` wipes saved recordings after a two-click confirm
- Replay sharing: `Recorder.getEvents()` returns the stored input spans, `Recorder.exportReplay()` emits `{ format = "ssf-replay", version = 1, eventCount, duration, events }` with timestamps rebased to zero, and `Recorder.importReplay(decoded)` requires that exact format and a numeric version 1, validates every event in the capped `MaxEvents` window (non-negative finite timestamps, whitelisted keys `W A S D Q F Space 1 2 3 4 G R M1`, clamped holds) before mutating anything, then clears active input state, replaces the buffer, re-mines patterns and saves. `Recorder.clear()` clears events, active input state and mined patterns, performs a best-effort save, and returns true whenever memory was cleared. Extras export/import uses `replay_v1.json` or the clipboard

### Extras (v1.5.0, kept in v1.9.0)

- **Persistent config and profiles**: preferences (fight options, auto block tuning, brain tuning and training focus, recorder limits, keybinds, extras options; never master toggles) auto-save to `SigmaAndSkibidiFights/config_v1.json` (format version 3) when file access is available and reload on start. Loading a v1 config keeps every non-timing preference, keybind and profile choice, but ignores the old slow auto block timing fields and old `Brain.APMLimit` so the v1.7.0 faster defaults apply; loading a v1 or v2 config drops the `Fights.UseUltimate` field so the Awakening sub-toggle starts OFF until it is saved again on v3; profile presets (`rush`, `turtle`, `techlab`, `chaos`) carry retuned auto block timings and APM limits. Saving is debounced after changes and fingerprinted. Built-in presets are `balanced`, `rush`, `turtle`, `techlab` and `chaos`; applying one resets tuning to its preset while preserving keybinds and forcing all master toggles OFF. Reset Preferences restores defaults and clears the active profile to Custom
- **Extras import validation**: brain and replay imports try the share/replay file first and fall back to clipboard JSON when the file is missing, stale, or fails validation; existing data is preserved until one candidate passes, and a failure is reported only after both candidates fail
- **Brain sharing**: export the learned policy to `brain_shared_v1.json` and the clipboard; import merge or replace from the share file or clipboard, with sanitized contexts, plans, numeric bounds and cap enforcement
- **Opponent adaptation**: per-target profiles in `adapt_v1.json`, live tracked count/name/tag/samples, toggle and reset in Extras, bounded plan bias injected into the plan scorer; samples the locked Target-mode key or the sticky Auto target and clears current state when disabled or when no target resolves
- **Combo practice**: enable, cycle through 12 Saitama practice targets, reset counters, and read reps, landed reps and hit rate; practice target takes precedence over Training Focus while eligible
- **Replay and telemetry export**: replay export/import plus a JSON telemetry snapshot to `telemetry_v1.json` (or clipboard) containing runtime state, preferences, brain stats, plan scores, recorder stats, auto block stats, adaptation, practice, recovery, keybind report and export status
- **Auto-recover and auto-wake**: watches the local humanoid `Died` signal; when Auto Recover is ON it records the death and waits for respawn, and when Rejoin After Recovery is also ON it schedules `TeleportService:Teleport(game.PlaceId, player)` after `RecoverDelay` (0.5..15 s), retrying failed teleports up to 3 total attempts before entering `rejoin failed`. A successful respawn cancels pending or in-flight rejoin state and resets the attempt counter; turning Auto Recover, Rejoin or Auto Wake off clears queued wake/rejoin flags. Auto Wake taps `Space` on respawn and while stunned (up to 4 attempts per stun, `WakeInterval` 0.2..2 s) only while Auto Wake is ON and Fights or Auto Block is running; Wake Now taps immediately. All recovery connections stop on unload and stop also resets transient recovery state and status to idle
- **Keybind conflict check**: reports invalid reserved keys and duplicate bindings, and Fix Conflicts repairs them and saves config. `KeybindGuard` (default ON) also enforces valid non-conflicting bindings on config load, reset, profile apply, and periodically (about once per second) while the script is running; when OFF, enforcement only runs through the explicit Fix Conflicts action

### Targeting

- **Auto** (default): the brain fights whichever enemy is nearest, sticks to that target until it is down or gone, and uses `Q` for TSB dashes. Far-away enemies are reached with forward dashes or side dash catches, never by walking them down.
- **Target Selector**: a modal roster listing every other player currently in the server plus any non-player dummy (such as the training dummy). The local player is shown as `(you)` and cannot be selected.
- Selecting a roster row locks the brain onto that single player or dummy, ignores everyone else, and waits while the locked target is dead or missing. Selecting a target turns Auto off.
- Pressing the **Auto** button returns to nearest-enemy targeting and clears the lock. Auto and Target are mutually exclusive through `Fights.TargetMode`.
- The Main tab shows the live target, current mode chip, enemy count, active plan, and target status card in read-only form.

### Interface

Dark blackflash-inspired Fights control panel (920 x 600) with a 232 px sidebar and six tabs, built only with Roblox instances, `UDim2`, `Color3` and `TweenService`. Text uses Rajdhani with Roblox FontWeight (SemiBold headings, Bold labels, Regular body), resolved at runtime with an Oswald/Gotham fallback when Rajdhani is unavailable. The v1.5.0 visual pass adds layered gradients, a subtle background dot matrix, lightning/energy accents, ambient glow, sheen highlights, custom vector/instance-drawn tab and emblem icons, status chips, ping indicator and version badge:

- **Home** - Fights Home layout: IN SERVER count, FIGHTS hero/profile banner with live auto block metrics (`REACTION`, `SLOW EXTRA`, `M1 DELAY`) and ping, SERVER CONTROL card with Rejoin Server and Server Hop, LIVE STATUS card, and CONTRIBUTORS credits card including the exact Ayer attribution row
- **Main** - one Auto Fight master switch, Target Selector button and Auto button, a read-only target status card, a compact AWAKENING card (sub-toggle switch plus AUTO / RECOVER / COUNTER mode chips), and a short usage note
- **Block** - master switch, block triggers, behavior toggles, rotation method, humanization switch and sliders, reset defaults
- **Brain** - training card at top with Training Mode and Learn From Me recorder switches, a Training Focus card (LEARN EVERYTHING chip plus 7 category chips: SIDE DASHES, DASHES, COMBOS, NORMAL PUNCH, CONSEC. PUNCHES, SHOVE, UPPERCUT, with a live hint showing ALL CATEGORIES or N / 7 SELECTED; clicking a category while Learn Everything is active focuses only that category, and toggling all 7 back on restores Learn Everything), Learning Tuning sliders, live stats, plan scores scroll list, save brain, reset learning (two-click confirm), clear my inputs (two-click confirm) with live learning/recorder hint
- **Extras** - persistent config/profile card (preset buttons, Save Config, Reset Config, config info), Brain Sharing card (Export, Import Merge, Import Replace, share info), Combo Practice card (toggle, cycle target, reset, reps/landed/rate), Opponent Adaptation card (toggle, tracked/name/tag/samples, reset), Recover and Wake card (Auto Recover, Rejoin, Auto Wake, Wake Now, stats), Replay and Telemetry card (Export Replay, Import Replay, Export Telemetry, stats), and Keybind Conflict card (report summary, Fix Conflicts)
- **Settings** - keybind capture rows with conflict status, status HUD overlay switch, license and credits card, save brain, unload script (two-click confirm)

The window is draggable, scales down on small viewports, and the hidden `S&S` chip is draggable and remembers its saved position in `getgenv().sigmaandskibidifights_restore_pos`.

The SERVER CONTROL shortcuts use the executor HTTP API when present (`request`, `http_request`, or `game:HttpGet`) to look up a same-region server through RoValra with a Roblox public servers fallback, then teleport with `TeleportService:TeleportToPlaceInstance`. When HTTP or teleporting is unavailable they report a failure notice instead of erroring.

## Re-running and Unloading

- Re-running the script calls the previous `getgenv().sigmaandskibidifights_unload` first, stops any legacy `M1AutoBlock`, removes stale GUI instances, then builds fresh
- Public API is exposed at `getgenv().sigmaandskibidifights` (`version`, `name`, `config`, `humanize`, `world`, `input`, `recorder`, `autoblock`, `brain`, `extras`, `gui`, `setEnabled`, `setAutoBlock`, `setTraining`, `setRecorder`, `clearRecording`, `setTargetMode`, `setAutoTarget`, `setUltimate`, `saveBrain`, `resetBrain`, `exportBrain`, `importBrain`, `applyProfile`, `saveConfig`, `resetConfig`, `toggle`, `toggleAutoBlock`, `unload`). `resetBrain` returns the actual boolean result from `Brain.resetLearning()` and `clearRecording` returns `Recorder.clear()`'s boolean. After unload, mutating API calls are no-ops returning false, even through retained function references, so stopped modules cannot be restarted
- Unload stops every module, disconnects all GUI connections, releases all inputs, removes GUI and HUD, forces masters off and `api.enabled = false`, and clears the public globals

## Repository Layout

| Path | Purpose |
| --- | --- |
| `sigmaandskibidifights.lua` | Bundled single-file deliverable |
| `src/build_header.lua` | Shared header, services, config, defaults |
| `src/humanize.luau` | Reaction timing, hold time, jitter, APM governor |
| `src/world.luau` | TSB player/character/enemy perception |
| `src/input.luau` | Continuous key holds, idempotent keyDown, bounded taps and auto-release |
| `src/recorder.luau` | Manual input recorder, pattern miner, learned timing provider |
| `src/autoblock.luau` | Humanized auto block |
| `src/brain.luau` | v1.9.0 frame-driven Saitama fight brain: program VM, 22 plans, strike/dash engines, global-mean learning, humanized aim, awakening state machine |
| `src/extras.luau` | Persistent config and profiles, brain sharing, opponent adaptation, combo practice, replay/telemetry export, recovery/wake, keybind guard |
| `src/gui.luau` | Six-tab Fights control panel with custom tab icons and runtime Rajdhani font resolver |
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

`tools/check_ssf.py` prints each compile and analyzer exit code and exits non-zero if any of them fail.

Rebuild and re-check locally:

```powershell
python .\tools\build_ssf.py
python .\tools\check_ssf.py build_header.lua humanize.luau world.luau input.luau recorder.luau autoblock.luau brain.luau extras.luau gui.luau main.luau
```

## License

MIT License with Attribution Requirement. See [LICENSE](LICENSE).

- Auto Block: Original work by Ayer (@aristooey), https://gitlab.com/aristooey/open-source
- Humanization layer, fight brain, input layer, and GUI: original additions for SigmaAndSkibidi Fights, released under the same license terms.
