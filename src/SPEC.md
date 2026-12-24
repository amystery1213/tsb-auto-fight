# SigmaAndSkibidi Fights - build spec (internal)

Single-file deliverable: `sigmaandskibidifights.lua` (bundled from `src/` modules by `tools/build_ssf.py`).
Target repo: `amystery1213/tsb-auto-fight` (public, `main`).
Game: Roblox - The Strongest Battlegrounds (TSB).
Version: `1.8.0` (`SSF.Version`).

## Hard constraints for the bundled script

- Valid Luau; `luau-compile --binary` exit 0.
- `luau-lsp analyze --platform=roblox --definitions=bench-auto/luau/globalTypes.d.luau --definitions=bench-auto/luau/executor.d.luau` exit 0 (default flags and with LuauSolverV2 flag if supported).
- UTF-8 **without BOM**, LF line endings, ASCII only (zero non-ASCII bytes).
- No `TODO`, `FIXME`, `stub`, placeholder functions. Everything shipped must work.
- No comments except the license header block and the module banner lines starting with `--` (keep comments minimal).
- All user-facing master toggles default OFF at execution (Fights, Auto Block, Training Mode, Learn From Me recorder, HUD overlay). Persisted config and preset profiles must never enable them.
- Every loop bounded or frame-driven; all connections stored and disconnected on unload; repeated execution must clean up stale GUI/instance first.
- Must not error if executor lacks `writefile`/`isfile`/`readfile`/`getcustomasset`/clipboard access (pcall guards).
- Attribution to Ayer (@aristooey) must be visible in GUI (Home, Settings, and sidebar footer) and repo README/LICENSE.

## Bundle layout (order)

`src/build_header.lua` then modules in this order:
1. `src/humanize.luau`      -> sets `SSF.Humanize`
2. `src/world.luau`         -> sets `SSF.World`
3. `src/input.luau`         -> sets `SSF.Input`
4. `src/recorder.luau`      -> sets `SSF.Recorder`
5. `src/autoblock.luau`     -> sets `SSF.AutoBlock`
6. `src/brain.luau`         -> sets `SSF.Brain`
7. `src/extras.luau`        -> sets `SSF.Extras`
8. `src/gui.luau`           -> sets `SSF.Gui`
9. `src/main.luau`          -> wires everything, hotkeys, starts nothing until enabled, returns public API

`src/build_header.lua` declares `local SSF = { ... services, LocalPlayer, PlayerGui, Config, Defaults, Version }`.
Every module file is a plain top-level chunk appended in order. It may assume these locals already exist:
`SSF`, services table, `LocalPlayer`, `PlayerGui`, `Mouse`, `CONFIG` (alias of `SSF.Config`).
Each module ends with `SSF.<Name> = <Name>` and defines `local <Name> = {}`.

## Shared config (`SSF.Config`)

```lua
SSF.Config = {
  Fights = {
    Enabled = false,          -- master fight brain
    Moveset = "StrongestHero",
    Style = "Normal",          -- Normal | Adaptive | Defensive | Aggressive
    UseSkills = true, UseCombos = true, UseTechs = true, UseDashes = true, UseSideDashes = true,
    AutoAim = true, HumanAim = true, GuardApproach = true,
    TargetMode = "Auto", TargetKey = "", TargetLabel = "",
    UseUltimate = false, UltimateMode = "Auto", UltimateHealth = 0.4, UltimateFarMin = 15.0,
    Aggression = 0.55, DashCooldown = 3.0, SkillCooldown = 4.0,
    ForwardDashCooldown = 5.0, SideDashCooldown = 2.0,
    SkillCooldowns = { NormalPunch = 20.0, ConsecutivePunches = 15.0, Shove = 10.0, Uppercut = 20.0 },
  },
  AutoBlock = {
    Enabled = false,
    blockM1 = true, blockDash = true, blockConsecutivePunches = true,
    facingCheck = true, autoM1 = true, rotate = true, rotateMethod = "BodyGyro",
    rescale = 1.0,            -- reaction scale (1 = human normal)
    Humanize = true,
    ReactionMin = 0.04, ReactionMax = 0.07, SlowChance = 0.02, SlowExtraMax = 0.05,
    MissChance = 0.0, HoldJitter = 0.02, CounterDelayMin = 0.03, CounterDelayMax = 0.07,
  },
  Brain = {
    Training = false,
    LearningRate = 0.35, Exploration = 0.06, SaveEvery = 20,
    Humanize = true, APMLimit = 480, AimStyle = "Human", LearnFromMe = false, PatternWeight = 0.45,
    LearnEverything = true,      -- true = train every category
    TrainTypes = {               -- all true by default; used when LearnEverything is false
      sideDashes = true, dashes = true, combos = true, normalPunch = true,
      consecutivePunches = true, shove = true, uppercut = true,
    },
  },
  Recorder = { Enabled = false, MaxEvents = 4000, MinSamples = 2 },
  Keys = { Toggle = "E", Gui = "RightControl", AutoBlock = "B" },
  Extras = {
    AutoPersist = true, ActiveProfile = "custom", OpponentAdaptation = true,
    AdaptStrength = 0.18, ComboPractice = false, ComboTarget = "m1_chain_3",
    AutoRecover = false, RecoverRejoin = false, RecoverDelay = 2.5,
    AutoWake = false, WakeInterval = 0.55, KeybindGuard = true,
  },
}
```

`SSF.Defaults` clones the initial sections (including `Extras` and `Brain.TrainTypes`) for Reset Preferences and preset construction.

## Module APIs

### Humanize (`SSF.Humanize`)
```lua
Humanize.rng() -> number in [0,1)
Humanize.range(min, max) -> number
Humanize.gaussian(mean, sd, lo, hi) -> number  -- clamped
Humanize.reactionDelay(minS, maxS, opts?) -> number
  -- opts: { slowChance=, slowExtra=, min=, max=, scale= }
  -- skewed toward lower-middle of range, occasional slow tail
Humanize.holdTime(minS, maxS) -> number
Humanize.jitter(amount) -> number in [-amount, amount]
Humanize.chance(p) -> boolean
Humanize.apm:new(limit) -> governor { tryConsume(cost?, now?) -> boolean, setLimit(n), getLimit() }
Humanize.setProfile(partialTable) -- updates defaults
Humanize.now() -> os.clock()
Humanize.formatMs(seconds) -> string  -- "183 ms"
```

### World (`SSF.World`)
```lua
World.isStunned(character) -> boolean   -- TSB stun/ragdoll detection
World.isBlocking(character) -> boolean
World.enemies(refresh?) -> array of enemy info:
  { character, root, humanoid, name, distance, flatDistance, health, maxHealth, hpRatio,
    stunned, blocking, dashing, velocity, position, lastDamageAt }
World.me() -> { character, root, humanoid, health, maxHealth, hpRatio, position, alive, fighting, blocking }
World.bestTarget(preferStunned?, stickyCharacter?) -> enemyInfo or nil
World.findByKey(key) -> enemyInfo, dead entry, or nil
World.resolveTarget(mode, key, stickyCharacter?, preferStunned?) -> enemyInfo or nil
World.roster(refresh?) -> array of { key, label, kind, alive, health, maxHealth, hpRatio, character, distance }
World.charStyle(character) -> string
World.clear() -- reset caches
```

### Input (`SSF.Input`)
```lua
Input.keyDown(keyCode, holdS?)           -- emits press on first call, extends auto-release expiry (default 3.0 s)
Input.keyUp(keyCode)
Input.tapKey(keyCode, holdS?)           -- VIM SendKeyEvent true/false, human hold if not given
Input.click(holdS?)                      -- humanized mouse1 down/up
Input.dash(dirKeyCode?)                  -- direction key optional + Q tap
Input.stop()                             -- release all keys / mouse
Input.releaseMouse()                     -- release held mouse button
Input.isDown(keyCode) -> boolean         -- script-held state
Input.isHeld(keyCode) -> boolean         -- live UserInputService:IsKeyDown check
Input.syntheticUntil(keyCode?) -> number  -- last synthetic tap timestamp (used by keybind guard)
Input.destroy()                          -- disconnect watchdog and release all inputs
```
All key events must be released on `Input.stop()` and auto-released after bounded time.

### AutoBlock (`SSF.AutoBlock`)
```lua
AutoBlock.start()                 -- install detectors; master toggle = CONFIG.AutoBlock.Enabled
AutoBlock.stop()
AutoBlock.setEnabled(bool)        -- updates CONFIG.AutoBlock.Enabled + runtime
AutoBlock.isEnabled() -> boolean
AutoBlock.setHumanize(bool)
AutoBlock.getStats() -> { blocks=, reactions=, lastReactionMs=, lastKind= }
AutoBlock.onBlocked = callback(character, move)
AutoBlock.onIncoming = callback(character, move, hitAt, endsAt, track, delay) -> boolean
```
Internals: adapted from `vendor/aristooey_autoblock.lua` (keep moveData/moves/threat detection/rotation/interrupts/followers/communicate/ActionCheck).
Humanization layer samples reaction delay from `CONFIG.AutoBlock`; block start is delayed but never later than `hitAt - 0.015` unless a miss roll skips the block; holds add sampled jitter; auto-M1 counter is delayed by `CounterDelayMin..Max`; pending reactions cancel on stop. Reserved keybinds are ignored by the hotkey layer.

### Brain (`SSF.Brain`)
```lua
Brain.start(), Brain.stop(), Brain.setEnabled(bool), Brain.setTraining(bool)
Brain.resetLearning(), Brain.save(), Brain.load()
Brain.setTargetMode(mode, key, label), Brain.isEnabled(), Brain.isTraining(), Brain.isBusy()
Brain.setUltimate(enabled?, mode?) -> (boolean, string)  -- optional args; mode Auto | Recover | Counter; disabling cancels an active awakening plan
Brain.exportPolicy() -> { format="ssf-brain-policy", version=1, exportedAt, payload={ version=2, contexts, stats } }  -- deep-copies contexts
Brain.importPolicy(decoded, mode) -> (boolean, message)  -- mode "merge" or "replace"; payload must be version 2 with table contexts/stats; rejects nonempty contexts that sanitize to zero entries; sanitizes plan ids and bounds before mutating
Brain.getStats() -> { fights, wins, losses, deaths, kills, damageDealt, damageTaken,
                      totalReward, avgReward, plans, contextCount, lastPlan, lastReward, updatedAt,
                      enabled, training, activePlan, activeRole, moveset, target, targetMode,
                      targetKey, targetLabel, enemies, busy,
                      ultEnabled, ultMode, ultActive, ultEngaged, ultPhase, ultStrongCount,
                      ultReadyHint, ultCasts, ultPunches, ultFlips, ultCounters, ultSpares,
                      ultFinishes, ultOutcome }
Brain.getPlanScores() -> array of { id, name, plays, mean, ucb, eligible }
Brain.onUpdate = callback  -- called at most 2/sec for GUI refresh
```
Design requirements:
- Runs indefinitely while enabled; training flag only toggles weight updates.
- Perception via `SSF.World`; actions via `SSF.Input` / mouse click / movement keys.
- Capabilities: spacing, strafing, retreat/bait, forward and side dashes, M1 x3 (hard cap) and M1-plus-skill chains, The Strongest Hero (Saitama) skills 1-4 (Normal Punch, Consecutive Punches, Shove, Uppercut), hit-confirmed uppercut/downslam/side-dash-catch follow-ups, low-HP/crowd retreat bias and stunned-enemy attack bias. The brain never walks toward the enemy (range gates only, gaps closed by side dash catch inside 12 studs or forward dash from 12 studs out) and never presses `F`; Auto Block alone owns blocking. 3M1 > Normal Punch aligns and fires Normal Punch immediately after the third M1.
- Contextual UCB1 bandit over plans; context key comes from distance bucket, enemy stunned, enemy blocking, enemy low (self-stunned suppresses plan eligibility). While Training is ON, settled plans score `dealt / 25 - 0.7 * taken / 25 + 4 * kills - 3 * deaths`, plus `+0.06` when damage was dealt or `-0.2` when an aggressive plan was attempted with no damage; entries settle once after the 1.35 s tail window, when the trail exceeds 8 entries, and whenever pending trail entries are swept on disable, stop, reset, or session clear.
- Extras hooks: `Extras.adaptBias(planId, ctx)` adds a bounded bonus in plan selection when opponent adaptation is ON; `Extras.practiceTarget()` takes precedence over Training Focus and forces the selected combo target whenever it is eligible, falling back to a utility plan when it is not; `notePlanLaunched` / `notePlanSettled` feed practice counters.
- Persistence to `SigmaAndSkibidiFights/brain_v2.json`, loading legacy `brain_v1.json` when v2 is absent (pcall-safe).
- Training Focus: when `CONFIG.Brain.LearnEverything == false` and Training is ON (and Combo Practice target is not active), `selectPlan` only considers plans whose `PLAN_CATEGORIES` entry is enabled in `CONFIG.Brain.TrainTypes` and falls back to utility plans only when no focused plan is eligible; `getPlanScores` follows the same practice and focus filter. `Brain.resetLearning()` settles pending trail entries, clears contexts/stats, and returns the boolean result of `Brain.save()`.
- Awakening (v1.8.0): `Brain.setUltimate(enabled?, mode?)` controls `CONFIG.Fights.UseUltimate` / `UltimateMode`; `UseUltimate` defaults false, is not a master toggle, is dropped by the v3 config migration, and profiles never enable it. `ultTick(now)` scans LocalPlayer Backpack/Character tools and boolean attributes (`awaken`, `seriousmode`) every 0.035 s for `Death Counter`, `Table Flip`, `Serious Punch`, `Omni Directional Punch`, presses `G` when ready/held and healthy enough, and launches `ULT_RECOVER_PLAN` or `ULT_COUNTER_PLAN` while the awakening is active. Recover retreats to `UltimateFarMin` and casts key `3` (Serious Punch) on a distant enemy or key `2` (Table Flip) as fallback. Counter arms while awakened (fast-plan bias, no skill plans while active so key `1` cannot be tapped as Normal Punch) and does not cast blind: `AutoBlock.onIncoming` calls `Brain.onIncoming` before blocking/rotation, which schedules `counterPending` with the attacker and reaction delay, then `ultTick` taps key `1` once, sets the 10.75 s stance window, snaps aim, and enters `ULT_COUNTER_PLAN`. While the counter is pending, in stance, or in the cinematic, `onIncoming` returns true so Auto Block cancels any held block and skips its own `F`/rotation. The runner watches for the captive cinematic by teleport/lock signals (no second key-1 tap), taps `R` to spare only when the victim is not the target, and finalizes `ultStats`. Awakening plans skip the APM governor, hold the script aim off `aimTick`, and end when the awakening deactivates or the plan reports done.
- Speed and timing: `stepFight(now)` runs on both Heartbeat and RenderStepped, resumes newly launched plans immediately, and chains up to `PLAN_LAUNCHES_PER_TICK = 3` zero-wait plans per tick (APM governor cost 1 per decision); dash lead and hold windows with success verification; non-blocking `Input.tapKey` presses for skills and dashes; strike gap 0.37-0.42 s (`STRIKE_GAP_MIN/MAX`), `STRIKE_RETRIES = 2`, pure range gates (`closeIntoRange` never walks) before strikes/skills, `pollDamage` default 0.011 s poll (min 0.006), M1 chains capped at 3 hits and land-tolerant (retry once after a whiff), combo runners use tight waits without between-step yields; aim reacts in 4-12 ms with root rate 24/38 focused, camera rate 18 base and 36 focused, accel 60, camera yaw computed from the root position (`World.rotateCameraToward(..., origin)`) and camera steering always active while not blocked by Auto Block rotation; world cache 0.016 s, roster 0.05 s, dummy 0.15 s; sticky target kept only within bestScore + 6.0.
- Learn From Me timings (used when `CONFIG.Brain.LearnFromMe` is true or `CONFIG.Recorder.Enabled` is true): median `m1Gap`, `jumpToM1`, `cpToM1`, `cpToUpper`, `upperNormal`, `shoveToM1`, `downslamCp`, `upperCatch`.
- The Strongest Hero plans: `strafe_guard`, `retreat_guard`, `bait_guard`, `forward_dash` (12+ studs, no upper gate), `side_catch` (inside 12 studs), `side_evade`, `m1_chain_3` (3 hits max), `m1_3_normal` (3M1 > Normal Punch), `m1_2_cp_m1_np` (2M1 > CP > M1 > Normal Punch), `cp_uppercut_normal` (CP > Uppercut > Normal Punch), `uppercut_normal` (Uppercut > Normal Punch), `m1_3_shove` (3M1 > Shove > M1), `m1_3_cp` (3M1 > Consecutive Punches), `downslam_cp` (3M1 > Downslam > Consecutive Punches), `uppercut_catch_shove` (Uppercut > side dash catch > Shove), `shove_poke` (Shove > M1), `normal_punch_poke`, `consecutive_punches`. Approach and M1 x4 plans were removed; no plan presses `F`.

### Recorder (`SSF.Recorder`)
Public API: `start`, `stop`, `destroy`, `setEnabled`, `isEnabled`, `isRecording`, `clear`, `reset` (alias of `clear`), `getPatterns`, `planBonus`, `getTiming`, `getStats`, `save`, `load`, `getEvents`, `exportReplay`, `importReplay`.
- Pattern ids: `m1_chain_3`, `m1_four`, `m1_3_normal`, `m1_2_cp_m1_np`, `cp_uppercut_normal`, `uppercut_normal`, `m1_3_shove`, `m1_3_cp`, `downslam_cp`, `uppercut_catch_shove`, `shove_poke`, `normal_punch_poke`, `consecutive_punches`, `forward_dash`, `side_catch`, `side_evade`.
- Learned timings: `m1Gap`, `jumpToM1`, `cpToM1`, `cpToUpper`, `upperNormal`, `shoveToM1`, `downslamCp`, `upperCatch`; stored in `SigmaAndSkibidiFights/input_v1.json` (`MinSamples` default 2). `Recorder.setEnabled` also syncs `CONFIG.Brain.LearnFromMe`.
- Training Focus filter applies to `getPatterns()`, `planBonus()`, and `getStats()`.
- `getEvents()` returns stored `{ t, k, hold }` spans; `exportReplay()` returns `{ format="ssf-replay", version=1, exportedAt, eventCount, duration, events }` with timestamps rebased to zero; `importReplay(decoded)` requires `format == "ssf-replay"`, `tonumber(version) == 1`, a nonempty `events` array, and validates every event in the capped `MaxEvents` window (finite non-negative `t`, whitelisted key `W A S D Q F Space 1 2 3 4 G R M1`, hold clamped 0..5) before mutating state, clears active input state, replaces the buffer, re-mines patterns and performs a best-effort save. Loaded saves are sanitized with the same key whitelist. `clear()` wipes events, active state and mined data, performs a best-effort save, and returns true whenever memory was cleared even if file access is unavailable.

### Extras (`SSF.Extras`)
```lua
Extras.start(), Extras.stop(), Extras.destroy()
Extras.getProfiles() -> { { id, label }, ... }  -- balanced, rush, turtle, techlab, chaos
Extras.profileLabel(id) -> string
Extras.saveConfig() -> boolean, Extras.loadConfig() -> boolean, Extras.resetPreferences() -> boolean
Extras.applyProfile(id) -> (boolean, message)  -- preserves keybinds, forces masters OFF
Extras.getConfigInfo() -> { path, loaded, available, autoPersist, profile, profileLabel, savedAt }
Extras.setAutoPersist(bool) -> boolean
Extras.adaptBias(planId, ctx) -> number
Extras.getAdaptStats() -> { enabled, strength, tracked, currentName, currentTag, samples, profiles, lastUpdatedAt }
Extras.resetAdaptation() -> boolean
Extras.setAdaptationEnabled(bool) -> boolean
Extras.practiceTarget() -> string or nil
Extras.getPracticeStats() -> { enabled, targetId, label, reps, landed, rate, lastResult, lastDealt, lastAt, targetCount }
Extras.setPracticeEnabled(bool) -> boolean, Extras.setPracticeTarget(id) -> boolean
Extras.cyclePracticeTarget() -> string, Extras.resetPractice() -> boolean
Extras.notePlanLaunched(planId), Extras.notePlanSettled(planId, dealt, taken)
Extras.exportBrain() -> (boolean, message), Extras.importBrain(mode) -> (boolean, message)
Extras.getShareInfo() -> { path, action, message, at }
Extras.exportReplay() -> (boolean, message), Extras.importReplay() -> (boolean, message)
Extras.exportTelemetry() -> (boolean, message), Extras.getExportInfo() -> { action, message, at, configPath, adaptPath, sharePath, replayPath, telemetryPath }
Extras.keybindReport() -> { valid, conflicts, invalid, bindings, summary }
Extras.fixKeybindConflicts() -> (number, message)
Extras.getRecoveryStats() -> { autoRecover, rejoin, autoWake, recoverDelay, wakeInterval, deaths, recoveries, wakes, rejoinAttempts, rejoinTries, rejoinInFlight, maxRejoinAttempts, awaitingRespawn, status, diedAt }
Extras.setAutoRecover(bool), Extras.setRecoverRejoin(bool), Extras.setAutoWake(bool)
Extras.wakeNow() -> boolean
```
Behavior:
- **Persistent config**: `SigmaAndSkibidiFights/config_v1.json` (`format="ssf-config"`, `version=3`, `CONFIG_VERSION = 3`; migrates v1/v2 files and drops `Fights.UseUltimate`). Preferences cover fight options, auto block tuning, brain tuning/training focus, recorder limits, keybinds and extras options; never master toggles. Loading a config whose version is missing or below 2 runs `migratePreferences`, which drops the v1 auto block timing fields (`ReactionMin`, `ReactionMax`, `SlowChance`, `SlowExtraMax`, `MissChance`, `HoldJitter`, `CounterDelayMin`, `CounterDelayMax`) and `Brain.APMLimit` so the v1.7.0 defaults apply while all other preferences, keybinds and the active profile survive. Auto-save is debounced and fingerprinted; `forceMastersOff` runs after load and profile apply. Keybind enforcement on load, reset and profile apply only runs when `KeybindGuard` is ON.
- **Profiles**: `balanced`, `rush`, `turtle`, `techlab`, `chaos` override tuning; applying one resets to the preset while preserving current keybinds (validated when `KeybindGuard` is ON) and leaves Fights/AutoBlock/Training/LearnFromMe/Recorder off. Profile auto block timings and APM limits are retuned for v1.7.0 (rush 0.04-0.06 s / 520, turtle 0.05-0.085 s / 340, techlab 0.04-0.065 s / 540, chaos 0.04-0.06 s / 600, all within GUI slider bounds). Reset Preferences restores `SSF.Defaults` and sets `ActiveProfile = "custom"`.
- **Opponent adaptation**: while Fights are armed, samples the resolved target (locked Target-mode key or sticky nearest Auto target) every 0.45 s into per-name EMA profiles (`samples`, `blockRate`, `dashRate`, `pressureRate`, `closeRate`, `stunRate`, tag `neutral|turtle|rush|pressure`), capped at 24 profiles, persisted to `SigmaAndSkibidiFights/adapt_v1.json` every ~5 s when dirty; pressure uses distance, dashing and computed closing speed. Current sample clears when adaptation is OFF, Fights are OFF, or no target resolves. `adaptBias` returns plan bias scaled by `AdaptStrength` (0..0.6), clamped to +/-0.55.
- **Combo practice**: 12 targets (`m1_chain_3`, `m1_3_normal`, `m1_2_cp_m1_np`, `cp_uppercut_normal`, `uppercut_normal`, `m1_3_shove`, `m1_3_cp`, `downslam_cp`, `uppercut_catch_shove`, `shove_poke`, `normal_punch_poke`, `consecutive_punches`), reps counted on launch and landed on dealt > 0; reset on target change. Practice selection takes precedence over Training Focus.
- **Brain sharing**: exports `ssf-brain-policy` payload to `brain_shared_v1.json` and clipboard; import tries the file and, when it is missing or fails validation, tries clipboard JSON, preferring `mode` merge (count-weighted mean per plan, context cap) or replace; sanitizes contexts and values and leaves existing data untouched when both candidates fail.
- **Replay/telemetry export**: replay export/import uses `replay_v1.json` or clipboard with the same file-then-clipboard fallback; telemetry `ssf-telemetry` JSON snapshot goes to `telemetry_v1.json` (or clipboard) with runtime state, preferences, brain stats, plan scores, recorder/autoblock stats, adaptation, practice, recovery, keybind report and export status.
- **Auto-recover and auto-wake**: watches local character humanoid `Died`; when `AutoRecover` is ON it tracks death and marks recovery on respawn; when `RecoverRejoin` is also ON it schedules `TeleportService:Teleport(game.PlaceId, player)` after `RecoverDelay` (0.5..15 s). Failed teleports retry after `RecoverDelay` up to 3 total attempts (`MAX_REJOIN_ATTEMPTS`), then stop with status `rejoin failed`; a successful teleport resets attempts, and a character respawn cancels pending/in-flight rejoin and resets attempt state. Disabling AutoRecover, RecoverRejoin or AutoWake clears the related pending, in-flight and wake flags. `AutoWake` taps `Space` on respawn and while stunned (max 4 attempts per stun, `WakeInterval` 0.2..2 s) only while `AutoWake` is ON and Fights or AutoBlock is active; `wakeNow()` taps immediately. All connections stop on unload and `Extras.stop()` resets transient recovery state, invalidates in-flight rejoin tokens, and returns status to idle.
- **Keybind validation**: reserved `F`, `LeftShift`, `RightShift`, `Escape`, `Unknown`; duplicate detection; `fixKeybindConflicts()` reverts conflicting binds to defaults where possible or unbinds and saves config. `KeybindGuard` (default ON) gates automatic enforcement during config load, reset, and profile apply, and the heartbeat re-checks bindings about once per second while the guard is ON and no profile is being applied; turning it OFF leaves only explicit `fixKeybindConflicts()` calls.

### GUI (`SSF.Gui`)
```lua
Gui.build(api) -> { visible, options, setVisible(bool), refresh(), destroy(), isCapturing() }
```
- Dark blackflash-inspired control panel (920 x 600 window, sidebar navigation, content area) built only with Instance.new / UDim2 / Color3 / TweenService. Rajdhani typography resolved at runtime (SemiBold headings, Bold labels, Regular body) with Oswald/Gotham fallback.
- Visual upgrade v1.5.0: gradient layers, background dot matrix, lightning/energy accents, ambient glow, sheen accents, custom vector/instance-drawn icon badges for every tab and emblem, status chips, ping indicator and version badge.
- Tabs: Home, Main, Block, Brain, Extras, Settings (six nav buttons; compact sidebar layout fits status card and version/credit footer; nav indicator and animation direction follow `PAGE_ORDER`/`PAGE_Y`).
- Home: IN SERVER count, FIGHTS banner with live auto block metrics (REACTION, SLOW EXTRA, M1 DELAY) and ping, SERVER CONTROL (Rejoin Server / Server Hop), LIVE STATUS card, credits including "Auto Block: Original work by Ayer (@aristooey)".
- Main: Auto Fight master switch (brain + auto block together), Target Selector modal (players + dummy; local player not selectable), Auto target button, read-only target status, compact AWAKENING card at y=506 h=38 (UseUltimate switch + AUTO/RECOVER/COUNTER chips wired through `api.setUltimate`), usage note.
- Block: master toggle, block trigger toggles, behavior toggles (facing check, counter M1, auto rotate), rotation method (BodyGyro/Camera), humanization toggle + sliders, DEFAULTS reset for AutoBlock tuning.
- Brain: training card (Training Mode + Learn From Me switches), Training Focus card (LEARN EVERYTHING chip + 7 category chips), Learning Tuning sliders, live stats card, plan scores card, action buttons SAVE BRAIN / RESET LEARNING / CLEAR MY INPUTS, live learning/recorder hint.
- Extras: profile/config card with preset buttons + SAVE CONFIG / RESET CONFIG and config info; brain sharing card (EXPORT / IMPORT MERGE / IMPORT REPLACE + share status); combo practice card (toggle, cycle target, reset, reps/landed/rate); opponent adaptation card (toggle, tracked/name/tag/samples, reset); recover and wake card (Auto Recover / Rejoin / Auto Wake switches + WAKE NOW + stats); replay/telemetry card (EXPORT REPLAY / IMPORT REPLAY / EXPORT TELEMETRY + stats); keybind conflict card with report summary and FIX CONFLICTS. All calls pcall-guarded and feature-detected; periodic refresh.
- Settings: keybind keycaps (Toggle, GUI, AutoBlock) with capture mode and conflict status, status HUD overlay switch (default OFF), license and credits card, SAVE BRAIN, UNLOAD SCRIPT (two-click confirm), version label.
- Fight capability toggles, style, aggression, and cooldowns are `CONFIG.Fights` fields only (no separate GUI tab).
- Exact credit "Auto Block: Original work by Ayer (@aristooey)" visible on Home, Settings, and the sidebar footer.

### Main (`src/main.luau`)
- Cleanup previous instance: `getgenv().sigmaandskibidifights_unload`, previous `M1AutoBlock` stop, and stale PlayerGui instances `SigmaAndSkibidiFightsGui`, `SigmaAndSkibidiGui`, `SigmaAndShibiGui`, `SkibidiAndSigmaGui`.
- Starts Brain/AutoBlock/Recorder/Extras in passive mode then forces Fights, AutoBlock, Training, LearnFromMe and recorder OFF so fresh execution always starts with masters off even when persisted config exists. Extra snapshots/falls back masters off before hotkey wiring.
- Build GUI, bind hotkeys: Toggle = switch Fights+AutoBlock master, GUI = show/hide, AutoBlock key toggles auto block only. Keybind changes read `CONFIG.Keys`; synthetic input lock protects capture.
- Public API is exposed at `getgenv().sigmaandskibidifights` (`version`, `name`, `config`, `humanize`, `world`, `input`, `recorder`, `autoblock`, `brain`, `extras`, `gui`, `setEnabled`, `setAutoBlock`, `setTraining`, `setRecorder`, `clearRecording`, `setTargetMode`, `setAutoTarget`, `setUltimate`, `saveBrain`, `resetBrain`, `exportBrain`, `importBrain`, `applyProfile`, `saveConfig`, `resetConfig`, `toggle`, `toggleAutoBlock`, `unload`). `resetBrain` returns the boolean from `Brain.resetLearning()`, and `clearRecording` returns `Recorder.clear()`'s boolean. Once unloaded, mutating API calls become no-ops returning false and cannot restart modules even through retained function references.
- Unload stops Extras, Brain, Recorder, AutoBlock, releases Input, clears World cache, destroys GUI, forces CONFIG masters off and `api.enabled = false`, clears globals, returns true.
