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

**v1.8.0** adds an optional Awakening mode for the Saitama kit on top of the v1.7.0 fight brain. The `UseUltimate` sub-toggle defaults OFF (it is not a master toggle and persisted config or profiles never enable it). When ON, the brain watches for awakening tools in the Backpack, character, or tool attributes and presses `G` when the fight is on and the awakening is ready:

- **Auto** (default): picks **Recover** while health is at or below `Fights.UltimateHealth` (0.40) and **Counter** otherwise.
- **Recover**: backs away from the nearest enemy toward `Fights.UltimateFarMin` (15 studs), then casts **Serious Punch** (key `3`) on the farthest enemy in range; **Table Flip** (key `2`) is the fallback when Serious Punch is unavailable or nobody is far enough.
- **Counter**: builds awakening meter aggressively by biasing the fight brain toward fast, high-APM plans while keeping skill plans off so key `1` is never mistaken for Normal Punch. Once awakened it arms **Death Counter** and keeps fighting with M1s and dashes until Auto Block detects an incoming attack animation inside the threat radius; it then taps key `1` once after the reaction delay, suppresses Auto Block's own `F` during the 10-second stance and the cinematic, and watches for the capture. If the captured victim is not the target, it taps `R` to **Spare** (up to 6 taps inside the opening window and confirms freedom); if the victim is the target, it lets the cinematic finish.
- Awakening casts bypass the APM governor and keep the script's own aim from fighting the snap aim. Live counts are exposed through `Brain.getStats()` (`ultEnabled`, `ultMode`, `ultActive`, `ultEngaged`, `ultPhase`, `ultStrongCount`, `ultCasts`, `ultPunches`, `ultFlips`, `ultCounters`, `ultSpares`, `ultFinishes`, `ultOutcome`) and controlled with `api.setUltimate(enabled?, mode?)` / `Brain.setUltimate(enabled?, mode?)`.

**v1.7.0** keeps the full v1.6.1 Saitama kit and ships a faster fight brain: the runner now ticks on both Heartbeat and RenderStepped, resumes newly launched plans immediately, chains up to 3 zero-wait plans per tick, and drops between-step yields from the combo runners. Observations are sampled every frame (0.016 s cache, 0.05 s roster), strikes poll target health in ~10 ms steps with 2 retries and up to 2 recovery attempts inside M1 chains, skill and dash presses use non-blocking taps, aiming reacts in 4-12 ms with higher root/camera turn rates, and the defaults for auto block reactions (40-70 ms), key holds, counter delays and the APM governor (480) are retuned. The build keeps all 16 Saitama patterns, four skills, seven training categories, 12 practice targets, and the v1.5.0 Extras backend: persistent config (v2, migrating v1 timing fields to the faster defaults) and preset profiles, shareable learned-brain policies, opponent adaptation, combo practice, replay and telemetry export, auto-recover with optional rejoin and auto-wake, keybind conflict checks, and the six-tab interface.

### Humanized Auto Block

Adapted from Ayer's open-source M1AutoBlock, rewritten to run inside this script with a human reaction layer on every block instead of a hard-coded instant response:

- Block triggers: M1 punches, dash attacks, consecutive punches
- Behavior: facing check, counter M1 after block, auto rotate toward the attacker (`BodyGyro` or `Camera`)
- Humanization: reaction min/max window (default 0.04-0.07 s), slow-reaction chance and extra delay (2% chance, up to 0.05 s extra), miss chance (default 0), hold jitter (0.02 s), counter M1 delay window (0.03-0.07 s), per-attacker throttle, bounded pending reactions
- Every pending reaction is cancelled on stop/unload, and inputs are released
- Live stats: blocks, reactions, last reaction time and kind

### Self-Learning Fight Brain

Runs and trains indefinitely while enabled. There is no run, turn, or time limit.

- The Strongest Hero (Saitama) move library plus generic fallback plans: spacing, strafing, retreat, bait, forward dash, side dash catch, side evade, M1 x3, **3M1 > Normal Punch**, **2M1 > Consecutive Punches > M1 > Normal Punch**, **Consecutive Punches > Uppercut > Normal Punch**, **Uppercut > Normal Punch**, **3M1 > Shove > M1**, **3M1 > Consecutive Punches**, **Downslam > Consecutive Punches**, **Uppercut > side dash catch > Shove**, **Shove > M1**, Normal Punch poke and Consecutive Punches. The brain never walks toward the enemy: gaps are closed with side dash catches or the forward dash, and M1 chains are capped at 3 hits so the 4th-M1 knockback is not spent. 3M1 > Normal Punch aligns and fires the skill immediately after the third hit. Uppercut > Consecutive Punches and 2M1 > Normal Punch are intentionally not built-in plans.
- Continuous movement intent layer: W/A/S/D are held down across plan steps and refreshed each heartbeat; the brain does not press `F` at all, Auto Block alone owns blocking and facing during blocks
- Per-slot cooldowns: separate forward dash (5 s), side dash (2 s), and Saitama skill cooldowns (Normal Punch 20 s, Consecutive Punches 15 s, Shove 10 s, Uppercut 20 s)
- Long-range forward dash AI: `W + Q` starts from 12 studs out with no upper gate (the selection ramp builds from 12 to 16 studs and gains bias on far targets), favoring blocking, airborne, stunned, retreating, or dashing targets while avoiding targets closing in fast. Side dash catch covers gaps inside 12 studs. The minimum range is re-checked before aiming, before the windup lead, and immediately before pressing `Q`; any abort leaves the cooldown untouched. The dash steer-tracks a 0.11 s velocity lead, verifies the dash by speed or the `JustForwardDashed` attribute within 0.26 s, and only then spends the 5 s cooldown; a failed press backs off for 0.35 s. It follows with an in-range dash strike and Normal Punch/M1 continuation.
- Humanized aiming: fast 4-12 ms reaction delay, small dead zones (0.012 rad root, 0.003 focused), capped root/camera turn rates with easing (24/38 root, 18 camera, accel 60; legacy ticks 46 root, 36 camera), rare small overshoot, velocity lead (0.06 s focused, 0.04 s normal), and continuous eased root turning toward the target unless stunned or Auto Block is rotating. Camera aim always steers toward the target yaw computed from the character root, not the camera position, and runs faster while focused, so shiftlock stays aligned with the enemy instead of drifting sideways; Auto Block rotation is left untouched while a block is held
- Hit-confirmed combo executor: every strike aligns root and camera, gates on range without walking, clicks once, polls the target's health for a real hit in ~10 ms steps, and settles for the next 0.37-0.42 s strike gap before continuing. Strikes retry twice with short backoff; M1 chains are capped at 3 hits and retry once on a whiff. Combo runners use tighter waits between steps (Consecutive Punches to M1/Uppercut 0.56-0.70 s, Uppercut to Normal Punch 0.075-0.13 s, Shove to M1 0.09-0.15 s, Downslam to Consecutive Punches 0.06-0.10 s, Uppercut catch 0.13-0.20 s). Uppercut, downslam, side-dash catch, and follow-up steps abort cleanly when a hit whiffs instead of firing the rest blind.
- Dual-tick plan runner: Heartbeat and RenderStepped both drive `stepFight`, so a yielded runner wakes on the next frame (about 40 ms at 25 FPS), newly launched plans resume in the same tick, and up to 3 zero-wait plans can launch and finish in one tick. Enemy and roster caches refresh every frame (0.016 s / 0.05 s), and stun/me checks call humanoid methods directly through pcall.
- Plan costs are bounded 1-5 and every plan carries a `maxTime`, so a stuck step can never hold the runner
- Contextual UCB1 bandit: 256-context cap built from distance bucket, enemy stunned, enemy blocking, and enemy low, with intentional plan bias, UCB exploration, an untrusted-plan bonus and a `TAIL_WINDOW` of 1.35 s so combo tail damage credits the plan that started it
- Learn From Me: when `CONFIG.Brain.LearnFromMe` is true (default `false`, also synced on by the recorder), the brain biases toward plans the recorder has mined from your manual inputs and uses your median `m1Gap`, `jumpToM1`, `cpToM1`, `cpToUpper`, `upperNormal`, `shoveToM1`, `downslamCp` and `upperCatch` timings
- Training Focus: `CONFIG.Brain.LearnEverything` (default `true`) trains every plan and recorder pattern; `CONFIG.Brain.TrainTypes` holds the seven categories `sideDashes`, `dashes`, `combos`, `normalPunch`, `consecutivePunches`, `shove`, `uppercut` (all `true` by default). With Training ON and Learn Everything off, auto-training plan selection only uses plans in the selected categories and falls back to utility approach/guard plans only when no focused plan is eligible; Learn From Me pattern mining and bonuses only count selected categories. Toggling all seven categories back on restores Learn Everything
- Reward (only while Training Mode is ON): a plan with damage dealt/taken, kills/deaths, or an attempted aggressive plan scores dealt / 25 - 0.7 x taken / 25 + 4 x kills - 3 x deaths, plus +0.06 when damage was dealt or -0.2 when an aggressive plan was attempted with no damage; each executed plan settles once (guarded against double settlement) after the 1.35 s tail window or when the trail exceeds 8 entries, and pending trail entries are settled on disable, stop, reset and session clear
- Humanized pacing: APM governor (480 default), reaction delays (0.04-0.07 s profile, skew toward the low end, 2% slow tail of up to 0.05 s), key hold jitter, occasional slips
- Speed and timing: dual-tick plan decisions whenever no runner is active, immediate relaunch of zero-wait plans, dash and combo plans favored over passive spacing, M1 x3 bias raised so 3M1 > Normal Punch chains fire often, non-blocking key taps for skills/dashes (tap default 0.03-0.055 s, click 0.035-0.06 s, Q dash delay 0.008-0.016 s, Q hold 0.03-0.05 s)
- Style bias: Normal, Adaptive, Defensive, Aggressive
- Capability toggles: Skills, Combos, Techs, Dashes, Side Dashes, Auto Aim, Human Aim, Guard Approach, Moveset, plus Aggression, Dash Cooldown, Skill Cooldown
- Training Mode ON updates learned values after every fight; OFF keeps fighting with learned weights and freezes learning
- Persistence to `SigmaAndSkibidiFights/brain_v2.json` when the executor exposes `writefile` / `readfile`; loads legacy `brain_v1.json` when v2 is absent; safe no-op when file access is unavailable
- Live stats: fights, wins, losses, kills, deaths, damage dealt, average reward, context count, last plan, busy state, and a sorted plan score table (plays, mean, UCB, eligible dot)
- Brain policy sharing: `Brain.exportPolicy()` emits the learned bandit contexts and stats; `Brain.importPolicy(decoded, "merge")` folds incoming plan values in by count-weighted mean, and `Brain.importPolicy(decoded, "replace")` loads the incoming policy after sanitizing contexts, plan ids and numeric bounds. Payloads must be version 2 with table `contexts` and `stats`, and a nonempty context table that sanitizes to zero valid contexts is rejected before any data changes. Export deep-copies contexts so saves and exports never expose live bandit tables. Export/import works through the Extras tab using `brain_shared_v1.json` or the clipboard
- Opponent adaptation biases plan choice without changing learned values: while Fights are armed and Opponent Adaptation is ON, the current target (the locked Target-mode key, or the sticky nearest Auto target) is sampled every 0.45 s, smoothed into per-player profiles (`blockRate`, `dashRate`, `pressureRate`, `closeRate`, `stunRate`) and tagged `turtle`, `rush`, `pressure` or `neutral`. Pressure uses distance, dashing state and computed closing speed. `Extras.adaptBias` adds a bounded bonus to matching plans (`AdaptStrength` 0..0.6, default 0.18), profiles persist to `adapt_v1.json`, and the current sample clears when disabled, when no target resolves, or when no master is running
- Combo practice: when enabled in Extras, plan selection forces the chosen practice target (for example 3M1 > Normal Punch, 2M1 > CP > M1 > Normal Punch, or Uppercut > Normal Punch; `Extras.practiceTarget()`) whenever it is eligible, taking precedence over Training Focus, and falls back to a utility plan when it is not. Launched reps and landed (dealt > 0) reps are counted in live practice stats

### Learn From Me Recorder

- Switch on the right half of the Brain tab card. When enabled and Auto Fight is not running, it listens to your manual inputs: `W A S D Q F Space 1 2 3 4 G R` and Left Mouse Button
- Ignores GUI typing, captured keybind prompts, game-processed input, and keys/mouse events sent by the script itself, so it never learns from synthetic input
- Stores timestamped press/release events (up to 4000, oldest 25% dropped when full) and autosaves to `SigmaAndSkibidiFights/input_v1.json` every 2.5 s and on stop/unload
- Mines recorded sequences into plan counts and median timings (`m1Gap`, `jumpToM1`, `cpToM1`, `cpToUpper`, `upperNormal`, `shoveToM1`, `downslamCp`, `upperCatch`): M1 x3, M1 x4, 3M1 > Normal Punch, 3M1 > Consecutive Punches, 2M1 > CP > M1 > Normal Punch, CP > Uppercut > Normal Punch, Uppercut > Normal Punch, 3M1 > Shove (and Shove > M1), Downslam > Consecutive Punches, Uppercut > side dash catch > Shove, Normal Punch poke, Consecutive Punches, forward dash and side catch/evade. M1 runs split at 0.9 s; a downslam is detected at the 4th-in-chain M1 when it follows a short Space tap with no S hold; dash direction classifies forward versus side (and side catch after a recent action versus side evade)
- Feeds the brain through `Recorder.planBonus` scaled by `Brain.PatternWeight` (0.45 default), filtered by Training Focus and applied only when `Brain.LearnFromMe` is true; requires `MinSamples` (2 default) occurrences before a pattern counts
- Brain tab shows recorder state (`OFF`, `REC`, `PAUSED` during fights) and a live inputs/patterns hint; `CLEAR MY INPUTS` wipes saved recordings after a two-click confirm
- Replay sharing: `Recorder.getEvents()` returns the stored input spans, `Recorder.exportReplay()` emits `{ format = "ssf-replay", version = 1, eventCount, duration, events }` with timestamps rebased to zero, and `Recorder.importReplay(decoded)` requires that exact format and a numeric version 1, validates every event in the capped `MaxEvents` window (non-negative finite timestamps, whitelisted keys `W A S D Q F Space 1 2 3 4 G R M1`, clamped holds) before mutating anything, then clears active input state, replaces the buffer, re-mines patterns and saves. `Recorder.clear()` clears events, active input state and mined patterns, performs a best-effort save, and returns true whenever memory was cleared. Extras export/import uses `replay_v1.json` or the clipboard

### Extras (v1.5.0, kept in v1.7.0)

- **Persistent config and profiles**: preferences (fight options, auto block tuning, brain tuning and training focus, recorder limits, keybinds, extras options; never master toggles) auto-save to `SigmaAndSkibidiFights/config_v1.json` (format version 3) when file access is available and reload on start. Loading a v1 config keeps every non-timing preference, keybind and profile choice, but ignores the old slow auto block timing fields and old `Brain.APMLimit` so the v1.7.0 faster defaults apply; loading a v1 or v2 config drops the `Fights.UseUltimate` field so the Awakening sub-toggle starts OFF until it is saved again on v3; profile presets (`rush`, `turtle`, `techlab`, `chaos`) carry retuned auto block timings and APM limits. Saving is debounced after changes and fingerprinted. Built-in presets are `balanced`, `rush`, `turtle`, `techlab` and `chaos`; applying one resets tuning to its preset while preserving keybinds and forcing all master toggles OFF. Reset Preferences restores defaults and clears the active profile to Custom
- **Extras import validation**: brain and replay imports try the share/replay file first and fall back to clipboard JSON when the file is missing, stale, or fails validation; existing data is preserved until one candidate passes, and a failure is reported only after both candidates fail
- **Brain sharing**: export the learned policy to `brain_shared_v1.json` and the clipboard; import merge or replace from the share file or clipboard, with sanitized contexts, plans, numeric bounds and cap enforcement
- **Opponent adaptation**: per-target profiles in `adapt_v1.json`, live tracked count/name/tag/samples, toggle and reset in Extras, bounded plan bias injected into the bandit planner; samples the locked Target-mode key or the sticky Auto target and clears current state when disabled or when no target resolves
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
| `src/brain.luau` | Contextual UCB1 fight brain, The Strongest Hero (Saitama) combo library, intent layer and humanized aim |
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
