# SigmaAndSkibidi Fights - build spec (internal)

Single-file deliverable: `sigmaandskibidifights.lua` (bundled from `src/` modules by `tools/build_ssf.py`).
Target repo: `amystery1213/tsb-auto-fight` (public, `main`).
Game: Roblox - The Strongest Battlegrounds (TSB).
Version: `1.9.0` (`SSF.Version`).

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
Brain.setUltimate(enabled?, mode?) -> (boolean, string)  -- optional args; mode Auto | Recover | Counter; disabling cancels an active awakening state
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
Brain.onUpdate = callback  -- called every 0.52 s for GUI refresh
```
Design requirements (v1.9.0 rewrite, Saitama / Strongest Hero only):
- Frame-driven brain, no coroutines: Heartbeat runs `syncConfig -> applyIntent -> perception -> updateStunTracking -> ultTick -> flushTrail -> stepProg -> neutral`, and RenderStepped runs `aimTick` plus `stepProg` while a program is active. Disabling Fights cancels the program, settles the trail, resets the session and saves when dirty.
- Program VM: `rt.prog = { def, ops, idx, nextAt, startedAt, deadline, mem, entry, targetChar, token, attempted }`. `OPS` implements `m1`, `skill`, `skill_if`, `skill_any`, `wait`, `after_dash`, `guard`, `chase`, `downslam`, `side_to`, `side_evade`, `forward_dash`, `hook`; an op returns `"done"`, `"abort"` or seconds to wait. The VM runs up to 8 op transitions per call, advances when `now >= prog.nextAt`, clears `mem` on each `"done"`, cancels on `deadline` (`maxTime`) and abandons programs whose `token` no longer matches `state.gen`. Scratch state lives in `prog.mem` (`strike`, `skill`, `dash`, `after`, `guard`, `chase`, `downslams`, `side`, `evade`, `fwd`, `hook`, `wait`).
- 22 plans: `strafe_guard`, `retreat_guard`, `bait_guard`, `forward_dash`, `side_catch`, `side_evade`, `hook_dash`, `m1_chain_3`, `m1_3_normal`, `m1_2_cp_m1_np`, `cp_uppercut_normal`, `uppercut_normal`, `m1_3_shove`, `m1_3_cp`, `downslam_cp`, `uppercut_catch_shove`, `shove_first` (Shove > M1 > M1 > Consecutive Punches / Normal Punch), `punish_chain` (3 M1 > first ready of Normal Punch / Consecutive Punches / Shove), `wake_punish` (chase + 3 M1, maxRange 999), `shove_poke`, `normal_punch_poke`, `consecutive_punches`. Every plan fills `skills`, `dashSlots`, `minRange`, `maxRange`, `maxTime`, `needsSkills`, `needsCombos` and `cost = clamp(1 + #skills + #dashSlots, 1, 5)`; `hook_dash` and `downslam_cp` are `tech` plans. No plan presses `F`.
- Plan eligibility: `planEligible` gates on the capability toggles (`UseSkills`, `UseCombos`, `UseTechs`, `UseDashes`, `UseSideDashes`), cooldown readiness (`slotReady` / `dashReady`), range, optional `requirePressure`, and blocks skill/combo/tech plans while the awakening is active unless the counter was used. Selection uses the global per-plan learned mean, an exploration term (`ucbScore`: untrusted plans get `mean + c * sqrt(log(totalN + 1)) + 0.05`), practice target and training focus filters, the `COMBO_ORDER` / `COMBO_WEIGHTS` tables, and two bounded bonuses added to each candidate weight: `learnBonus(plan)` (when `LearnFromMe` or `Recorder.Enabled` is on, `clamp(PatternWeight, 0, 2) * 1.5 * clamp(Recorder.planBonus(plan.id), 0, 1)`, 0 otherwise) and `adaptBonus(planId, ctx)` (`clamp(Extras.adaptBias(planId, ctx), -0.6, 0.6)`, 0 when unavailable); both apply to combo plans and `adaptBonus` also applies to utility plan weights.
- Neutral decision order: a running program or engaged awakening returns first; dead or stunned self stops movement; target signature change clears sticky/lock; missing target stops movement; the crit window after an Auto Block event (`onBlocked` sets `critAt` and `critUntil` 0.26-0.35 s; while the block is held `critSeen` stops movement, after release `critUntil` opens 0.10-0.16 s) fires `punish_chain` (when Normal Punch, Consecutive Punches or Shove is ready) or `m1_chain_3` inside `STRIKE_RANGE`, or `wake_punish` inside `STRIKE_RANGE + 5`; incoming threat (`threatAtMe`: dash within 0.28 s with velocity/block signals, decisions inside within 0.24 s, or dashing speed > 35 closing in, within 11 studs) side-evades when the enemy is dashing, block is not held and the Side dash is ready, otherwise stops; stunned enemies run `COMBO_ORDER`; the wake window (0.55 s after a stun ends) fires `wake_punish` inside 14 studs while unblocked; blocked enemies inside `STRIKE_RANGE + 0.35` try `shove_first`, `shove_poke`, `hook_dash`, `normal_punch_poke`, then orbit; the evasive window (0.32 s after a wake-up dash) calls `tryTrackDash`; inside `STRIKE_RANGE` unblocked enemies get `pickCombo`; then `tryTrackDash` (`hook_dash` -> `side_catch` -> `forward_dash`); then `pickUtility` (`strafe_guard` / `retreat_guard` / `bait_guard`); otherwise `neutralMove` orbits at ~6.2 studs and flips strafe direction every 0.28-0.75 s.
- Strike engine: `strikeStep` runs ready -> pre -> click -> poll -> settle/finish, using the learned `m1Gap` (clamped 0.30-0.65 s) or 0.37-0.42 s, click hold 0.032-0.052 s, timeout `min(0.24, max(0.14, gap * 0.55))`, retry backoff 0.04-0.06 s plus 0.04 s per attempt, `rt.nextM1At = now + gap` (reset to 0 on a whiff) and M1 chains capped at 3. Skills use `SKILL_DATA` (NormalPunch key 1, 20 s, timeout 0.5 s, range +0.65; ConsecutivePunches key 2, 15 s, 0.36 s, +0.55; Shove key 3, 10 s, 0.3 s, +0.55; Uppercut key 4, 20 s, 0.36 s, +0.60) with per-skill hold and after-wait windows.
- Dash engine: `dashStep` leads 0.03-0.05 s while polling direction, re-checks range, records the cooldown baseline, taps `Q` for 0.032-0.05 s, then verifies a Forward dash by speed >= 42 or `JustForwardDashed`, or a Side dash by >= 1.5 studs of movement or speed >= 35, with 0.26 s / 0.10 s deadlines; a failed press backs off `dashReadyAt[slot] = now + 0.35`; success calls `markDashUsed`. `forward_dash` needs >= 12 studs, steers with a 0.11 s velocity lead, rides <= 0.42 s (breaks at <= 5.2 studs or after passing when distance <= 8.5; passes when closest approach < 7.5 and current distance > closest + 1.6) and finishes with `after_dash` (M1 range +0.5 -> Normal Punch when blocked and ready -> M1 range +0.45). `side_catch` side-dashes toward `enemy + velocity * 0.08` and homes to 4.6 studs or 0.26 s. `side_evade` stops, faces, aligns and perpendicular side-dashes on a random sign. `hook_dash` (5-10.5 studs) side-dashes perpendicular to the enemy, flipped toward their back point (`enemyPos - enemyLook * 2.2`), and orbits <= 0.85 s while re-aligning every 0.008-0.012 s until `enemyLook:Dot(normalize(me - enemy)) < -0.25`, then M1s at range +0.6. `downslam` waits until `rt.nextM1At - jumpLead` (learned `jumpToM1` 0.02-0.11 s, default 0.03-0.06 s), faces, taps Space (0.028-0.045 s), re-aligns and M1s at range +0.9 with a 0.28 s hit timeout.
- Learning and attribution: reward = `dealt - 0.5 * taken + 4 * kills - 3 * deaths`; plan entries settle once after the 1.35 s `TAIL_WINDOW` (max 8 trail entries) on any dealt/taken/kill/death or attempted aggressive role; `stats` always update, `recordUpdate` writes `learned.contexts.global[planId] = { n, mean }` (running mean, `n` capped at 1e8, `mean` clamped to +/-1e5) only while Training is ON. `getPlanScores` returns plays/mean/ucb/eligible for all 22 plans with practice and training focus filters.
- Persistence and sharing: saves to `SigmaAndSkibidiFights/brain_v3.json` (`{ version = 2, updatedAt, contexts, stats }`), falls back to reading legacy `SigmaAndSkibidiFights/brain_v2.json` when v3 is absent (pcall-safe). `exportPolicy` deep-copies contexts into the `ssf-brain-policy` wrapper; `importPolicy` accepts the wrapper or a bare payload (both version 2), merges by count-weighted mean or replaces, uses `MAX_CONTEXTS = 256`, context keys 1-24 chars, and rejects nonempty contexts that sanitize to zero valid entries.
- Aim: `aimTick` on RenderStepped uses a 0.04 s velocity lead (0.05 s while focused via `faceUntil`), root turn `(focused ? 20 : 13) * dt` unless Auto Block is rotating, camera turn `(focused ? 16 : 11) * dt` via `World.rotateCameraToward` from the root position; it skips while stunned, dead, under awakening lock-aim or engaged.
- Awakening (v1.9.0 state machine, no coroutines): `Brain.setUltimate(enabled?, mode?)` controls `CONFIG.Fights.UseUltimate` / `UltimateMode`; `UseUltimate` defaults false, is not a master toggle, is dropped by the v3 config migration, and profiles never enable it. `ultTick` scans LocalPlayer Backpack/Character tools and boolean attributes (`awaken`, `seriousmode`) every 0.035 s for `Death Counter`, `Table Flip`, `Serious Punch`, `Omni Directional Punch`, and taps `G` (0.05-0.085 s) while ready and healthy enough. Recover phases `engage -> retreat -> aim -> cast` (retreat to `UltimateFarMin` for up to 1.85 s; aim at the farthest enemy in range for Serious Punch key 3, else Table Flip key 2; recast once at +0.38 s; ride until +10.6 s) then `no_skill` / `wait_enemy` / `done`. Counter arms with `buildBias = true` (fast plans, no skill plans while active); `AutoBlock.onIncoming` returns true and schedules `counterPending` (delay clamped 0.0-0.25 s) while awake, and `ultTick` taps key 1 once, sets the 10.75 s stance, snaps aim and enters the `counter` phases (`engage`, `cast`, `stance`, cinematic detect, `finish`, `spare`); it taps `R` to spare when the victim is not the target (up to 6 attempts, >= 0.18 s apart, inside 1.9 s, confirming freedom after 0.55 s) and ends at `castAt + 24`. Awakening state skips the APM governor and locks the aim; `onBlocked` / `onIncoming` are installed on `SSF.AutoBlock` at `Brain.start()` and cleared on stop.
- Learn From Me timings (used when `CONFIG.Brain.LearnFromMe` is true or `CONFIG.Recorder.Enabled` is true): `m1Gap` (0.30-0.65 s), `jumpToM1` (0.02-0.11 s) and per-op learned waits (`shoveToM1`, `downslamCp`, `cpToM1`, `cpToUpper`, `upperNormal`, `upperCatch`) clamped by each op's `lmin`/`lmax`; training focus (`LearnEverything` / `TrainTypes`) filters plans through `PLAN_CATEGORIES` (19 non-utility plans) and practice targets through `Extras.practiceTarget()`.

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
