-- AutoBlock: humanized auto block for SigmaAndSkibidi Fights, adapted from M1AutoBlock by Ayer (@aristooey), MIT with attribution.
local AutoBlock: any = {}
local Human = SSF.Humanize

local running = false
local generation = 0
local pendingReactions = {}
local blockedAttacker: any = nil
local observedEnabled = false
local syncConnection: RBXScriptConnection? = nil
local stats = {
    blocks = 0,
    reactions = 0,
    lastReactionMs = 0,
    lastKind = "none",
}


local NETWORK_FLAGS = {
    {name = "S2PhysicsSenderRate", value = "2147483647", default = nil :: string?},
    {name = "DataSenderRate", value = "240", default = nil :: string?},
    {name = "PhysicsSenderMaxBandwidthBps", value = "2147483647", default = nil :: string?},
}

for _, flag in NETWORK_FLAGS do
    local read, current = pcall(getfflag, flag.name)
    flag.default = read and current ~= nil and tostring(current) or nil
end


local lastPing = 0
local pingItem: any = (Stats :: any).PerformanceStats and (Stats :: any).PerformanceStats.Ping

local pingMilliseconds: any

pingMilliseconds = function()
    if pingItem then
        local read, value = pcall(pingItem.GetValue, pingItem)
        if read then
            lastPing = tonumber(value) or lastPing
        end
    end
    return lastPing
end

pingMilliseconds()

local flat: any

flat = function(vector: any)
    return Vector3.new(vector.X, 0, vector.Z)
end

local rootOf: any

rootOf = function(character: any)
    return character and character:FindFirstChild("HumanoidRootPart")
end


local MARGIN = 0
local HOLD_PADDING = 0.1
local OPEN_PADDING = 0.08
local LAG = 0.1
local COUNTER_TURN = 0.35
local AIM_LEAD_JITTER = 0.04


local moveData = {
    placeId = 10449761463,
    placeVersion = 17652,
    measured = "2026-11-21",
    windupJitter = 0.017,

    uppercut = {animation = "rbxassetid://10503381238", length = 1.000, windup = 0.350},

    dash = {
        animation = "rbxassetid://10479335397",
        length = 0.733,
        windup = 0.440,
        hold = 1.100,
        forwardMin = 0.0,
        forwardMax = 30.0,
        facing = 45,
        decide = 0.75,
    },

    consecutivePunches = {
        animation = "rbxassetid://10466974800",
        length = 1.833,
        windup = 0,
        forward = 10.0,
        side = 4.33,
        endAttribute = "LastCleanup",
        active = 1.4,
        minimum = 0.15,
        cap = 2.0,
    },

    lethalWhirlwindStream = {
        animation = "rbxassetid://12296882427",
        followUp = "rbxassetid://12296113986",
        length = 0.683,
        windup = 0.450,
        forward = 9.0,
        side = 4.6,
        settle = 0.2,
        cap = 2.8,
    },

    bindingCloth = {
        animation = "rbxassetid://125955606488863",
        followUp = "rbxassetid://95034083206292",
        length = 1.133,
        windup = 0.400,
        forward = 11.3,
        side = 4.95,
        settle = 0.2,
        cap = 1.3,
    },
    dashAssist = {window = 0.6, close = 28},

    closeSnap = {extra = 6, angle = 135},

    dashAnimations = {["rbxassetid://10479335397"] = true},

    sameMovesAs = {Monster = "Hunter"},

    boxes = {
        forward = 7.5,
        side = 4.42,
        characters = {
            Bald = {back = 1.48},
            Hunter = {back = 1.46},
            Cyborg = {back = 1.18, forwardByNumber = {[4] = 15.0}},
            Ninja = {back = 2.01},
            Batter = {back = 2.5},
            Esper = {back = 1.5},
            Blade = {back = 1.46},
            Purple = {back = 1.79},
            Zombie = {
                Axe = {back = 1.48},
                Deagles = {back = 1.75, forwardByNumber = {[4] = 11.84}},
            },
            KJ = {back = 1.5},
            Tech = {back = 1.54},
        },
    },

    characters = {
        Bald = {
            {animation = "rbxassetid://10469493270", length = 0.433, windup = 0.183},
            {animation = "rbxassetid://10469630950", length = 0.413, windup = 0.150},
            {animation = "rbxassetid://10469639222", length = 0.493, windup = 0.233},
            {animation = "rbxassetid://10469643643", length = 0.433, windup = 0.183},
        },
        Hunter = {
            {animation = "rbxassetid://13532562418", length = 0.533, windup = 0.182},
            {animation = "rbxassetid://13532600125", length = 0.456, windup = 0.166},
            {animation = "rbxassetid://13532604085", length = 0.678, windup = 0.216},
            {animation = "rbxassetid://13294471966", length = 0.911, windup = 0.280},
        },
        Cyborg = {
            {animation = "rbxassetid://13491635433", length = 0.456, windup = 0.184},
            {animation = "rbxassetid://13296577783", length = 0.556, windup = 0.250},
            {animation = "rbxassetid://13295919399", length = 0.678, windup = 0.267},
            {animation = "rbxassetid://13295936866", length = 0.944, windup = 0.297},
        },
        Ninja = {
            {animation = "rbxassetid://13370310513", length = 0.475, windup = 0.234},
            {animation = "rbxassetid://13390230973", length = 0.570, windup = 0.184},
            {animation = "rbxassetid://13378751717", length = 0.545, windup = 0.233},
            {animation = "rbxassetid://13378708199", length = 0.377, windup = 0.200},
        },
        Batter = {
            {animation = "rbxassetid://14004222985", length = 0.400, windup = 0.217},
            {animation = "rbxassetid://13997092940", length = 0.520, windup = 0.300},
            {animation = "rbxassetid://14001963401", length = 0.853, windup = 0.317},
            {animation = "rbxassetid://14136436157", length = 0.640, windup = 0.367},
        },
        Esper = {
            {animation = "rbxassetid://16515503507", length = 0.500, windup = 0.150},
            {animation = "rbxassetid://16515520431", length = 0.500, windup = 0.150},
            {animation = "rbxassetid://16515448089", length = 0.567, windup = 0.233},
            {animation = "rbxassetid://16552234590", length = 0.567, windup = 0.183},
        },
        Blade = {
            {animation = "rbxassetid://15259161390", length = 0.573, windup = 0.234},
            {animation = "rbxassetid://15240216931", length = 0.590, windup = 0.183},
            {animation = "rbxassetid://15240176873", length = 0.627, windup = 0.283},
            {animation = "rbxassetid://15162694192", length = 0.680, windup = 0.233},
        },
        Purple = {
            {animation = "rbxassetid://17889458563", length = 0.467, windup = 0.183},
            {animation = "rbxassetid://17889461810", length = 0.433, windup = 0.150},
            {animation = "rbxassetid://17889471098", length = 0.667, windup = 0.217},
            {animation = "rbxassetid://17889290569", length = 0.417, windup = 0.183},
        },
        Zombie = {
            {weapon = "Axe", animation = "rbxassetid://125361499827663", length = 0.483, windup = 0.200},
            {weapon = "Axe", animation = "rbxassetid://105701432344953", length = 0.517, windup = 0.200},
            {weapon = "Axe", animation = "rbxassetid://104293439261333", length = 0.567, windup = 0.233},
            {weapon = "Axe", animation = "rbxassetid://114460992057353", length = 0.883, windup = 0.283},
            {weapon = "Deagles", animation = "rbxassetid://111644455066361", length = 0.667, windup = 0.216},
            {weapon = "Deagles", animation = "rbxassetid://112778933066374", length = 0.533, windup = 0.200},
            {weapon = "Deagles", animation = "rbxassetid://80488470577181", length = 0.633, windup = 0.250},
            {weapon = "Deagles", animation = "rbxassetid://117726521294150", length = 0.900, windup = 0.283},
        },
        KJ = {
            {animation = "rbxassetid://17325510002", length = 0.433, windup = 0.133},
            {animation = "rbxassetid://17325513870", length = 0.467, windup = 0.133},
            {animation = "rbxassetid://17325522388", length = 0.444, windup = 0.099},
            {animation = "rbxassetid://17325537719", length = 0.689, windup = 0.167},
        },
        Tech = {
            {animation = "rbxassetid://123005629431309", length = 0.433, windup = 0.183},
            {animation = "rbxassetid://100059874351664", length = 0.417, windup = 0.150},
            {animation = "rbxassetid://104895379416342", length = 0.500, windup = 0.217},
            {animation = "rbxassetid://134775406437626", length = 0.500, windup = 0.233},
        },
    },
}


local moves = {}
local byAnimation = {}

local addMove: any

addMove = function(move: any)
    byAnimation[move.animation] = move
end

local boxFor: any

boxFor = function(character: any, weapon: any, number: any)
    local entry = moveData.boxes.characters[character]
    entry = weapon and entry[weapon] or entry
    return {
        forward = entry.forwardByNumber and entry.forwardByNumber[number] or moveData.boxes.forward,
        back = entry.back,
        side = moveData.boxes.side,
    }
end

for character, entries in moveData.characters do
    local counts = {}
    for _, entry in entries do
        local weapon = entry.weapon or ""
        counts[weapon] = (counts[weapon] or 0) + 1
        addMove({
            kind = "m1",
            character = character,
            weapon = entry.weapon,
            number = counts[weapon],
            animation = entry.animation,
            windup = entry.windup,
            box = boxFor(character, entry.weapon, counts[weapon]),
        })
    end
end

local widestBack: any

widestBack = function()
    local widest = 0
    for _, entry in moveData.boxes.characters do
        if entry.back then
            widest = math.max(widest, entry.back)
        else
            for _, weaponEntry in entry do
                widest = math.max(widest, weaponEntry.back)
            end
        end
    end
    return widest
end

addMove({
    kind = "m1",
    character = "any",
    number = 4,
    animation = moveData.uppercut.animation,
    windup = moveData.uppercut.windup,
    box = {forward = moveData.boxes.forward, back = widestBack(), side = moveData.boxes.side},
})

addMove({
    kind = "dash",
    character = "any",
    animation = moveData.dash.animation,
    windup = moveData.dash.windup,
    hold = moveData.dash.hold,
    dash = moveData.dash,
})

addMove({
    kind = "consecutivePunches",
    character = "Bald",
    animation = moveData.consecutivePunches.animation,
    windup = moveData.consecutivePunches.windup,
    hold = moveData.consecutivePunches.cap,
    box = {
        forward = moveData.consecutivePunches.forward,
        back = moveData.boxes.characters.Bald.back,
        side = moveData.consecutivePunches.side,
    },
    barrage = moveData.consecutivePunches,
})

addMove({
    kind = "lethalWhirlwindStream",
    character = "Hunter",
    animation = moveData.lethalWhirlwindStream.animation,
    windup = moveData.lethalWhirlwindStream.windup,
    hold = moveData.lethalWhirlwindStream.cap,
    box = {
        forward = moveData.lethalWhirlwindStream.forward,
        back = moveData.boxes.characters.Hunter.back,
        side = moveData.lethalWhirlwindStream.side,
    },
    stream = moveData.lethalWhirlwindStream,
})

addMove({
    kind = "bindingCloth",
    character = "Monster",
    animation = moveData.bindingCloth.animation,
    windup = moveData.bindingCloth.windup,
    hold = moveData.bindingCloth.cap,
    box = {
        forward = moveData.bindingCloth.forward,
        back = moveData.boxes.characters.Hunter.back,
        side = moveData.bindingCloth.side,
    },
    cloth = moveData.bindingCloth,
})

function moves.find(animation: any)
    return byAnimation[animation]
end


local BLOCK_KEY = Enum.KeyCode.F

local block = {} :: {
    onPress: ((retry: boolean) -> ())?,
    onReacted: (() -> ())?,
    canBlock: (character: any) -> boolean,
    hold: (seconds: number) -> boolean,
    release: () -> (),
    cancel: () -> (),
    start: () -> (),
    stop: () -> (),
    isPressed: () -> boolean,
}
local pressed = false
local releaseAt = 0
local blockConnection: RBXScriptConnection? = nil

local actionCheck: any = nil
do
    local module = ReplicatedStorage:FindFirstChild("ActionCheck")
    local loaded = module and select(2, pcall(require, module))
    if type(loaded) == "table" and type(loaded.Check) == "function" then
        actionCheck = loaded
    end
end

local communicate: any

communicate = function()
    local character = LocalPlayer.Character
    return character and character:FindFirstChild("Communicate")
end

local userHoldsBlock: any

userHoldsBlock = function()
    return UserInputService:IsKeyDown(BLOCK_KEY) and not UserInputService:GetFocusedTextBox()
end

local canAct: any

canAct = function(character: any)
    if not actionCheck then
        return true
    end
    local ok = false
    local allowed: any = nil
    task.spawn(function()
        ok, allowed = pcall(actionCheck.Check, actionCheck, character, {"Block"})
    end)
    return not ok or (allowed ~= nil and allowed ~= false)
end

block.canBlock = canAct

local canRetry: any

canRetry = function(character: any)
    if not character then
        return false
    end
    if character:GetAttribute("Blocking") or userHoldsBlock() then
        return false
    end
    return canAct(character)
end

local press: any

press = function(remote: any, retry: any)
    remote:FireServer({Tick = 1, Goal = "KeyPress", Key = BLOCK_KEY, MousePos = Mouse.Hit})
    if block.onPress then
        block.onPress(retry)
    end
end

local releaseKey: any

releaseKey = function()
    pressed = false
    if userHoldsBlock() then
        return false
    end
    local remote = communicate()
    if remote then
        remote:FireServer({Goal = "KeyRelease", Key = BLOCK_KEY, Tick = 1})
    end
    return true
end

function block.hold(seconds: any)
    if not running or not CONFIG.AutoBlock.Enabled then
        return false
    end
    local remote = communicate()
    local character = LocalPlayer.Character
    if not (remote and character) then
        return false
    end
    releaseAt = math.max(releaseAt, os.clock() + math.max(seconds or 0, 0))
    if pressed or character:GetAttribute("Blocking") or userHoldsBlock() then
        return true
    end
    if not canAct(character) then
        return false
    end
    pressed = true
    press(remote, false)
    return true
end

local endBlock: any

endBlock = function(reacted: any)
    if releaseKey() and reacted and block.onReacted then
        block.onReacted()
    end
end

function block.release()
    if pressed then
        endBlock(true)
    end
end

function block.cancel()
    if pressed then
        endBlock()
    end
end

function block.isPressed()
    return pressed
end

local onBlockHeartbeat: any

onBlockHeartbeat = function()
    if not pressed then
        return
    end
    if not running or not CONFIG.AutoBlock.Enabled then
        block.cancel()
        return
    end
    if os.clock() >= releaseAt then
        endBlock()
        return
    end
    local remote = communicate()
    if remote and canRetry(LocalPlayer.Character) then
        press(remote, true)
    end
end

function block.start()
    if blockConnection then
        return
    end
    blockConnection = RunService.Heartbeat:Connect(onBlockHeartbeat)
end

function block.stop()
    if blockConnection then
        blockConnection:Disconnect()
        blockConnection = nil
    end
    if pressed then
        releaseKey()
    end
    releaseAt = 0
end


local HITBOX_PREFIX = "Hitbox_"
local MOTION_WINDOW = 0.12
local MOTION_KEEP = 0.4
local MIN_SPAN = 0.03
local MAX_TURN_RATE = 8
local MAX_TURN = 1.5

local Live = Workspace:WaitForChild("Live")

local threats = {}
local threatConnections = {}
local pendingThreats = {}
local threatHandlers: any = nil
local threatsActive = false
local threatEpoch = 0
local watcherConnections = {}
local watcherTokens = {}

local connectThreat: any

connectThreat = function(signal: any, callback: any)
    local connection = signal:Connect(callback)
    if not threatsActive then
        connection:Disconnect()
        return
    end
    table.insert(threatConnections, connection)
end

local watcherAlive: any

watcherAlive = function(character: any, epoch: any, token: any)
    return epoch == threatEpoch and threatsActive and watcherTokens[character] == token and character.Parent ~= nil
end

local dropWatcher: any

dropWatcher = function(character: any)
    watcherTokens[character] = nil
    local connections = watcherConnections[character]
    if connections then
        watcherConnections[character] = nil
        for _, connection in connections do
            connection:Disconnect()
        end
    end
end

local connectWatcher: any

connectWatcher = function(character: any, epoch: any, token: any, signal: any, callback: any)
    if not watcherAlive(character, epoch, token) then
        return
    end
    local connection = signal:Connect(callback)
    if not watcherAlive(character, epoch, token) then
        connection:Disconnect()
        return
    end
    local connections = watcherConnections[character]
    if not connections then
        connections = {}
        watcherConnections[character] = connections
    end
    table.insert(connections, connection)
end

local motion = {}
local dashAt = {}
local dashSource = {}
local decisions = {}

local FORWARD_DASH_ATTRIBUTE = "JustForwardDashed"

local isDashAttribute: any

isDashAttribute = function(name: any)
    return name == FORWARD_DASH_ATTRIBUTE
end

local frameYaw: any

frameYaw = function(frame: any)
    local look = frame.LookVector
    return math.atan2(-look.X, -look.Z)
end

local wrapAngle: any

wrapAngle = function(angle: any)
    return (angle + math.pi) % (2 * math.pi) - math.pi
end

local trackMotion: any

trackMotion = function()
    if not threatsActive then
        return
    end
    local now = os.clock()
    for _, model in Live:GetChildren() do
        local root = rootOf(model)
        if root then
            local history = motion[model]
            if not history then
                history = {}
                motion[model] = history
            end
            table.insert(history, {t = now, position = root.Position, yaw = frameYaw(root.CFrame)})
            while history[1] and now - history[1].t > MOTION_KEEP do
                table.remove(history, 1)
            end
        end
    end
end

local estimateMotion: any

estimateMotion = function(model: any, now: any)
    local history = motion[model]
    local newest = history and history[#history]
    if not newest then
        return Vector3.zero, 0
    end
    local oldest
    for _, sample in history do
        if now - sample.t <= MOTION_WINDOW then
            oldest = sample
            break
        end
    end
    local span = oldest and newest.t - oldest.t or 0
    if span < MIN_SPAN then
        return Vector3.zero, 0
    end
    local velocity = flat(newest.position - oldest.position) / span
    local turn = wrapAngle(newest.yaw - oldest.yaw) / span
    return velocity, math.clamp(turn, -MAX_TURN_RATE, MAX_TURN_RATE)
end

local fasterOf: any

fasterOf = function(measured: any, reported: any)
    return reported.Magnitude > measured.Magnitude and reported or measured
end

local predictFrame: any

predictFrame = function(root: any, velocity: any, turn: any, horizon: any)
    local angle = math.clamp(turn * horizon, -MAX_TURN, MAX_TURN)
    return CFrame.new(root.Position + velocity * horizon) * CFrame.Angles(0, angle, 0) * root.CFrame.Rotation
end

local inRange: any

inRange = function(minePosition: any, theirPosition: any, box: any)
    return (minePosition - theirPosition).Magnitude <= box.forward + MARGIN
end

local insideBox: any

insideBox = function(frame: any, position: any, box: any)
    local offset = frame:PointToObjectSpace(position)
    local forward = -offset.Z
    return forward >= -box.back and forward <= box.forward + MARGIN and math.abs(offset.X) <= box.side + MARGIN / 2
end

local inReachBox: any

inReachBox = function(character: any, frame: any, shift: any, box: any)
    local found = false
    for _, part in character:GetChildren() do
        if part:IsA("BasePart") and part.Name:sub(1, #HITBOX_PREFIX) == HITBOX_PREFIX then
            found = true
            if insideBox(frame, part.Position + shift, box) then
                return true
            end
        end
    end
    return not found and insideBox(frame, rootOf(character).Position + shift, box)
end

local reaches: any

reaches = function(character: any, frame: any, shift: any, box: any)
    if CONFIG.AutoBlock.facingCheck then
        return inReachBox(character, frame, shift, box)
    end
    return inRange(rootOf(character).Position + shift, frame.Position, box)
end

local inDashLane: any

inDashLane = function(distance: any, dash: any)
    return distance >= dash.forwardMin and distance <= dash.forwardMax + MARGIN
end

local facesToward: any

facesToward = function(frame: any, from: any, target: any, limit: any)
    local look = flat(frame.LookVector)
    local offset = flat(target - from)
    if offset.Magnitude < 0.1 or look.Magnitude < 0.1 then
        return true
    end
    return look.Unit:Dot(offset.Unit) >= math.cos(limit)
end

local dashFacesMe: any

dashFacesMe = function(threat: any, mine: any, theirs: any, now: any)
    local limit = math.rad(threat.move.dash.facing)
    if facesToward(theirs.CFrame, theirs.Position, mine.Position, limit) then
        return true
    end
    local horizon = math.max(threat.hitAt - now, 0) + LAG
    local velocity, turn = estimateMotion(threat.character, now)
    velocity = fasterOf(velocity, flat(theirs.AssemblyLinearVelocity))
    local predicted = predictFrame(theirs, velocity, turn, horizon)
    return facesToward(predicted, predicted.Position, mine.Position + flat(mine.AssemblyLinearVelocity) * horizon, limit)
end

local inCloseSnap: any

inCloseSnap = function(mine: any, theirs: any, box: any)
    local offset = flat(mine.Position - theirs.Position)
    if offset.Magnitude > box.forward + moveData.closeSnap.extra + MARGIN then
        return false
    end
    return facesToward(theirs.CFrame, theirs.Position, mine.Position, math.rad(moveData.closeSnap.angle))
end

local resolve: any

resolve = function(threat: any)
    local now = os.clock()
    local mine, theirs = rootOf(LocalPlayer.Character), rootOf(threat.character)
    local facingCheck = CONFIG.AutoBlock.facingCheck
    if threat.move.dash then
        if mine and theirs then
            local distance = flat(mine.Position - theirs.Position).Magnitude
            if inDashLane(distance, threat.move.dash) and (not facingCheck or dashFacesMe(threat, mine, theirs, now)) then
                threatHandlers.onThreat(threat.character, threat.move, threat.hitAt, threat.endsAt, threat.track)
                return true
            end
        end
        return now >= threat.expires
    end
    if mine and theirs then
        local horizon = math.max(threat.hitAt - now, 0) + LAG
        local velocity, turn = estimateMotion(threat.character, now)
        velocity = fasterOf(velocity, flat(theirs.AssemblyLinearVelocity))
        local shift = flat(mine.AssemblyLinearVelocity) * horizon
        local dashed = dashAt[threat.character]
        local box = threat.move.box
        local inside
        if dashed and now - dashed <= moveData.dashAssist.window then
            inside = flat(mine.Position - theirs.Position).Magnitude <= box.forward + moveData.dashAssist.close + MARGIN
        else
            inside = reaches(LocalPlayer.Character, theirs.CFrame, Vector3.zero, box)
                or reaches(LocalPlayer.Character, predictFrame(theirs, velocity, 0, horizon), shift, box)
                or reaches(LocalPlayer.Character, predictFrame(theirs, velocity, turn, horizon), shift, box)
                or (facingCheck and inCloseSnap(mine, theirs, box))
        end
        decisions[threat.character] = {
            t = now,
            inside = inside and true or false,
            distance = flat(mine.Position - theirs.Position).Magnitude,
            speed = velocity.Magnitude,
            turn = turn,
            horizon = horizon,
        }
        if inside then
            threatHandlers.onThreat(threat.character, threat.move, threat.hitAt, threat.endsAt, threat.track)
            return true
        end
    end
    return now >= threat.expires
end

local KIND_FLAGS = {
    m1 = "blockM1",
    dash = "blockDash",
    consecutivePunches = "blockConsecutivePunches",
    lethalWhirlwindStream = "blockLethalWhirlwindStream",
    bindingCloth = "blockBindingCloth",
}

local openDecision: any

openDecision = function(character: any, move: any, track: any)
    local c: any = CONFIG.AutoBlock
    if not (threatsActive and c.Enabled) then
        return
    end
    if not c[KIND_FLAGS[move.kind]] then
        return
    end
    local now = os.clock()
    local playing = track.Speed > 0 and track.Length / track.Speed or track.Length
    local threat = {
        character = character,
        move = move,
        hitAt = now + move.windup,
        endsAt = now + math.max(playing, move.windup + HOLD_PADDING, move.hold or 0),
        track = track,
        expires = now + (move.dash and move.dash.decide or move.barrage and move.barrage.active or math.max(move.windup - pingMilliseconds() / 1000 - OPEN_PADDING, 0)),
    }
    if not resolve(threat) then
        table.insert(pendingThreats, threat)
    end
end

local resolvePending: any

resolvePending = function()
    if not threatsActive then
        return
    end
    for index = #pendingThreats, 1, -1 do
        if resolve(pendingThreats[index]) then
            table.remove(pendingThreats, index)
        end
    end
end

local watchAttacker: any

watchAttacker = function(character: any, epoch: any, token: any)
    connectWatcher(character, epoch, token, character.AttributeChanged, function(name: any)
        if watcherAlive(character, epoch, token) and isDashAttribute(name) then
            dashAt[character] = os.clock()
            dashSource[character] = name
        end
    end)
    local humanoid = character:WaitForChild("Humanoid", 5)
    if not watcherAlive(character, epoch, token) then
        return
    end
    local animator = humanoid and humanoid:WaitForChild("Animator", 5)
    if not (animator and watcherAlive(character, epoch, token)) then
        return
    end
    connectWatcher(character, epoch, token, animator.AnimationPlayed, function(track: any)
        if not watcherAlive(character, epoch, token) then
            return
        end
        local animation = track.Animation.AnimationId
        if moveData.dashAnimations[animation] then
            dashAt[character] = os.clock()
            dashSource[character] = animation
        end
        local move = moves.find(animation)
        if move then
            openDecision(character, move, track)
        end
    end)
end

function threats.start(callbacks: any)
    threatHandlers = callbacks
    threatsActive = true
    threatEpoch += 1
    local epoch = threatEpoch
    local consider: any
    consider = function(character: any)
        if character ~= LocalPlayer.Character and character:IsA("Model") then
            dropWatcher(character)
            local token = {}
            watcherTokens[character] = token
            task.spawn(function()
                watchAttacker(character, epoch, token)
            end)
        end
    end
    for _, character in Live:GetChildren() do
        consider(character)
    end
    connectThreat(Live.ChildAdded, consider)
    connectThreat(Live.ChildRemoved, function(model: any)
        dropWatcher(model)
        pendingReactions[model] = nil
        motion[model] = nil
        dashAt[model] = nil
        dashSource[model] = nil
        decisions[model] = nil
    end)
    connectThreat(RunService.Heartbeat, trackMotion)
    connectThreat(RunService.Heartbeat, resolvePending)
end

function threats.stop()
    threatsActive = false
    threatEpoch += 1
    for _, connection in threatConnections do
        connection:Disconnect()
    end
    table.clear(threatConnections)
    for character in watcherConnections do
        dropWatcher(character)
    end
    table.clear(watcherConnections)
    table.clear(watcherTokens)
    table.clear(pendingThreats)
    table.clear(motion)
    table.clear(dashAt)
    table.clear(dashSource)
    table.clear(decisions)
    threatHandlers = nil
end


local reaction = {}
local attributeConnection: RBXScriptConnection? = nil
local characterConnection: RBXScriptConnection? = nil

local disconnectAttribute: any

disconnectAttribute = function()
    if attributeConnection then
        attributeConnection:Disconnect()
        attributeConnection = nil
    end
end

local watchReaction: any

watchReaction = function(character: any, onReaction: any)
    disconnectAttribute()
    attributeConnection = character:GetAttributeChangedSignal("BlockReact"):Connect(function()
        if math.abs(character:GetAttribute("BlockReact") or 0) > 0 then
            onReaction()
        end
    end)
end

function reaction.start(onReaction: any)
    if LocalPlayer.Character then
        watchReaction(LocalPlayer.Character, onReaction)
    end
    characterConnection = LocalPlayer.CharacterAdded:Connect(function(character: any)
        watchReaction(character, onReaction)
    end)
end

function reaction.stop()
    disconnectAttribute()
    if characterConnection then
        characterConnection:Disconnect()
        characterConnection = nil
    end
end


local target: any = {}
local expiries = {}

function target.add(character: any, expires: any)
    expiries[character] = math.max(expiries[character] or 0, expires)
end

function target.current()
    local mine = rootOf(LocalPlayer.Character)
    local now = os.clock()
    local nearest, nearestDistance
    for attacker, expires in expiries do
        local root = attacker.Parent and attacker:FindFirstChild("HumanoidRootPart")
        if expires <= now or not root then
            expiries[attacker] = nil
        elseif mine then
            local distance = (root.Position - mine.Position).Magnitude
            if not nearestDistance or distance < nearestDistance then
                nearest, nearestDistance = root, distance
            end
        end
    end
    return nearest
end

function target.release(character: any)
    expiries[character] = nil
end

function target.clear()
    table.clear(expiries)
end


local BINDING = "M1AutoBlockRotate"
local PRIORITY = Enum.RenderPriority.Camera.Value - 1
local MIN_OFFSET = 0.1
local MIN_LEAD = 0.1
local MAX_LEAD = 1
local MAX_SHIFT_RATIO = 0.5
local GYRO_TORQUE = 1e9
local GYRO_STIFFNESS = 2e6
local GYRO_DAMPING = 2e3

local rotate: any = {methods = {"BodyGyro", "Camera"}}
local constructors = {}
local rotateEnabled, selectedMethod = false, rotate.methods[1]
local session
local controllers

local yawOf: any

yawOf = function(direction: any)
    return math.atan2(-direction.X, -direction.Z)
end

local isCameraInput: any

isCameraInput = function(object: any)
    return type(rawget(object, "getRotation")) == "function" and type(rawget(object, "getZoomDelta")) == "function"
end

local isCameraModule: any

isCameraModule = function(object: any)
    return rawget(object, "activeMouseLockController") ~= nil and rawget(object, "cameraTypeChangedConn") ~= nil
end

local findCameraControllers: any

findCameraControllers = function()
    local found = {} :: {input: any, module: any}
    local scanned, objects = pcall(function()
        return getgc(true)
    end)
    for _, object in scanned and objects or {} do
        if type(object) == "table" then
            if not found.input and isCameraInput(object) then
                found.input = object
            elseif not found.module and isCameraModule(object) then
                found.module = object
            end
            if found.input and found.module then
                break
            end
        end
    end
    return found
end

local predictedPosition: any

predictedPosition = function(aim: any)
    local lead = math.clamp(pingMilliseconds() / 1000, MIN_LEAD, MAX_LEAD) + LAG
    if CONFIG.AutoBlock.Humanize then
        lead = math.max(MIN_LEAD, lead + Human.jitter(AIM_LEAD_JITTER))
    end
    local velocity = fasterOf((estimateMotion(aim.Parent, os.clock())), flat(aim.AssemblyLinearVelocity))
    local shift = velocity * lead
    local mine = rootOf(LocalPlayer.Character)
    if mine then
        local limit = flat(aim.Position - mine.Position).Magnitude * MAX_SHIFT_RATIO
        if shift.Magnitude > limit then
            shift = shift.Unit * limit
        end
    end
    return aim.Position + shift
end

local steering: any

steering = function(character: any)
    local root = rootOf(character)
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if root and humanoid and not character:FindFirstChild("Ragdoll") then
        return root, humanoid
    end
    return nil
end

local newAutoRotateLock: any

newAutoRotateLock = function()
    local locked, original
    return {
        hold = function(humanoid: any)
            if humanoid ~= locked then
                if locked then
                    locked.AutoRotate = original
                end
                locked, original = humanoid, humanoid.AutoRotate
            end
            humanoid.AutoRotate = false
        end,
        release = function()
            if locked then
                locked.AutoRotate = original
                locked = nil
            end
        end,
    }
end


function constructors.BodyGyro()
    local gyro = Instance.new("BodyGyro")
    gyro.Name = "M1AutoBlockGyro"
    gyro.MaxTorque = Vector3.new(0, GYRO_TORQUE, 0)
    gyro.P = GYRO_STIFFNESS
    gyro.D = GYRO_DAMPING
    local autoRotate = newAutoRotateLock()
    local heldRoot, heldRotation, beforePhysics

    local idle: any

    idle = function()
        heldRoot, heldRotation = nil, nil
        if beforePhysics then
            beforePhysics:Disconnect()
            beforePhysics = nil
        end
        autoRotate.release()
        gyro.Parent = nil
    end

    local holdHeading: any

    holdHeading = function(root: any, heading: any)
        heldRoot, heldRotation = root, heading.Rotation
        if not beforePhysics then
            beforePhysics = RunService.PreSimulation:Connect(function()
                if heldRoot and heldRoot.Parent then
                    heldRoot.CFrame = CFrame.new(heldRoot.Position) * heldRotation
                    heldRoot.AssemblyAngularVelocity = Vector3.zero
                end
            end)
        end
    end

    return {
        step = function(character: any, aim: any)
            local root, humanoid = steering(character)
            local offset = root and aim and flat(predictedPosition(aim) - root.Position)
            if not (offset and offset.Magnitude > MIN_OFFSET) then
                idle()
                return
            end
            autoRotate.hold(humanoid)
            local heading = CFrame.lookAt(root.Position, root.Position + offset)
            root.CFrame = heading
            root.AssemblyAngularVelocity = Vector3.zero
            gyro.Parent = root
            gyro.CFrame = heading
            holdHeading(root, heading)
        end,
        release = function()
            idle()
            gyro:Destroy()
        end,
    }
end


function constructors.Camera()
    if not (controllers and controllers.input) then
        controllers = findCameraControllers()
    end
    local input, module = controllers.input, controllers.module
    local original = input and input.getRotation
    local pending, locking = Vector2.zero, false

    local hook: any

    hook = function(...)
        local rotation = original(...)
        if typeof(rotation) ~= "Vector2" then
            return rotation
        end
        if locking then
            rotation = Vector2.new(0, rotation.Y)
        end
        rotation += pending
        pending = Vector2.zero
        return rotation
    end

    local hooked = input and pcall(function()
        input.getRotation = hook
    end)

    local engaged, seenLocked, stopped = false, false, false

    local shiftlockOn: any

    shiftlockOn = function()
        return UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
    end

    local toggleMouseLock: any

    toggleMouseLock = function()
        local controller = module and module.activeMouseLockController
        if type(controller) == "table" and not controller:GetIsMouseLocked() then
            controller:OnMouseLockToggled()
        end
    end

    local holdShiftlock: any

    holdShiftlock = function()
        if not engaged then
            engaged = true
            if not shiftlockOn() then
                task.spawn(pcall, toggleMouseLock)
            end
        end
        if shiftlockOn() then
            seenLocked = true
        elseif seenLocked then
            stopped = true
        end
        return not stopped
    end

    local drop: any

    drop = function()
        locking = false
        pending = Vector2.zero
    end

    local idle: any

    idle = function()
        engaged, seenLocked, stopped = false, false, false
        drop()
    end

    local aimCamera: any

    aimCamera = function(camera: any, origin: any, point: any)
        local wanted = flat(point - origin)
        if wanted.Magnitude < MIN_OFFSET then
            return
        end
        local turn = wrapAngle(yawOf(wanted) - yawOf(camera.CFrame.LookVector))
        if hooked then
            locking = true
            pending = Vector2.new(-turn, 0)
        else
            camera.CFrame = CFrame.new(camera.CFrame.Position) * CFrame.Angles(0, turn, 0) * camera.CFrame.Rotation
        end
    end

    return {
        step = function(character: any, aim: any)
            local camera = Workspace.CurrentCamera
            local root = steering(character)
            if not (root and aim and camera) then
                idle()
                return
            end
            if holdShiftlock() then
                aimCamera(camera, root.Position, predictedPosition(aim))
            else
                drop()
            end
        end,
        release = function()
            idle()
            if hooked and input.getRotation == hook then
                input.getRotation = original
            end
        end,
    }
end


local stopSession: any


stopSession = function()
    if session then
        RunService:UnbindFromRenderStep(BINDING)
        session.release()
        session = nil
    end
end

local stepSession: any

stepSession = function()
    if not running or not CONFIG.AutoBlock.Enabled or not CONFIG.AutoBlock.rotate then
        stopSession()
        return
    end
    if session then
        session.step(LocalPlayer.Character, target.current())
    end
end

local startSession: any

startSession = function()
    stopSession()
    local c = CONFIG.AutoBlock
    if not (running and c.Enabled and c.rotate and rotateEnabled) then
        return
    end
    local construct = constructors[selectedMethod]
    if not construct then
        return
    end
    session = construct()
    RunService:BindToRenderStep(BINDING, PRIORITY, stepSession)
end

function rotate.face(character: any, expires: any)
    local c = CONFIG.AutoBlock
    if running and rotateEnabled and c.Enabled and c.rotate then
        target.add(character, expires)
        stepSession()
    end
end

function rotate.release(character: any)
    target.release(character)
end

function rotate.setEnabled(value: any)
    rotateEnabled = value
    if not value then
        target.clear()
    end
    startSession()
end

function rotate.setMethod(value: any)
    selectedMethod = constructors[value] and value or rotate.methods[1]
    if rotateEnabled then
        startSession()
    end
end

function rotate.stop()
    rotateEnabled = false
    target.clear()
    stopSession()
end


local physics: any = {}
local applied = false

function physics.start()
    if applied then
        return
    end
    applied = true
    for _, flag in NETWORK_FLAGS do
        if not pcall(setfflag, flag.name, flag.value) then
            warn("AutoBlock: could not set " .. flag.name)
        end
    end
end

function physics.stop()
    if not applied then
        return
    end
    applied = false
    for _, flag in NETWORK_FLAGS do
        if flag.default then
            pcall(setfflag, flag.name, flag.default)
        end
    end
end


local aliveCharacter: any


aliveCharacter = function()
    local character = LocalPlayer.Character
    if not character or not character.Parent then
        return nil
    end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if humanoid and humanoid.Health <= 0 then
        return nil
    end
    return character
end

local autoM1 = {}

function autoM1.remember(attacker: any)
    blockedAttacker = attacker
end

local counterRange: any

counterRange = function()
    local c = CONFIG.AutoBlock
    local a = tonumber(c.CounterDelayMin) or 0
    local b = tonumber(c.CounterDelayMax) or 0
    local lo, hi = math.min(a, b), math.max(a, b)
    return math.max(lo, 0), math.max(hi, 0)
end

function autoM1.react()
    local attacker = blockedAttacker
    blockedAttacker = nil
    local c = CONFIG.AutoBlock
    if not (running and c.Enabled and c.autoM1 and attacker) then
        return
    end
    local brainMod = rawget(SSF, "Brain")
    if type(brainMod) == "table" and type(brainMod.isBusy) == "function" and brainMod.isBusy() then
        return
    end
    local owner = aliveCharacter()
    if not owner then
        return
    end
    local token = generation
    local lo, hi = counterRange()
    local delay = c.Humanize and Human.range(lo, hi) or 0
    task.delay(delay, function()
        if token ~= generation or not running then
            return
        end
        local cc = CONFIG.AutoBlock
        if not (cc.Enabled and cc.autoM1) then
            return
        end
        local brainNow = rawget(SSF, "Brain")
        if type(brainNow) == "table" and type(brainNow.isBusy) == "function" and brainNow.isBusy() then
            return
        end
        if LocalPlayer.Character ~= owner or not owner.Parent then
            return
        end
        local ownerHumanoid = owner:FindFirstChildOfClass("Humanoid")
        if ownerHumanoid and ownerHumanoid.Health <= 0 then
            return
        end
        if not attacker.Parent then
            return
        end
        local attackerHumanoid = attacker:FindFirstChildOfClass("Humanoid")
        if attackerHumanoid and attackerHumanoid.Health <= 0 then
            return
        end
        local remote = communicate()
        if not remote then
            return
        end
        local turned, failure = pcall(rotate.face, attacker, os.clock() + COUNTER_TURN)
        if not turned then
            warn("AutoBlock: counter rotation failed (" .. tostring(failure) .. ")")
        end
        remote:FireServer({Tick = 1, Goal = "LeftClick", MousePos = Mouse.Hit})
        local hold = cc.Humanize and Human.range(0.06, 0.12) or 0.08
        task.delay(hold, function()
            if token ~= generation or not running then
                return
            end
            if not CONFIG.AutoBlock.Enabled then
                return
            end
            if LocalPlayer.Character ~= owner or not owner.Parent then
                return
            end
            local humanoid = owner:FindFirstChildOfClass("Humanoid")
            if humanoid and humanoid.Health <= 0 then
                return
            end
            local current = communicate()
            if current then
                current:FireServer({Tick = 1, Goal = "LeftClickRelease"})
            end
        end)
    end)
end


local INTERRUPT_TOLERANCE = 0.08
local interrupts = {}
local holds = {}
local holdConnections = {}

local dropHold: any

dropHold = function(token: any)
    holds[token] = nil
    local connection = holdConnections[token]
    if connection then
        holdConnections[token] = nil
        connection:Disconnect()
    end
end

local pruneHolds: any

pruneHolds = function(now: any)
    for token, endsAt in holds do
        if endsAt <= now then
            dropHold(token)
        end
    end
end

local holdsRemain: any

holdsRemain = function()
    local now = os.clock()
    for token, endsAt in holds do
        if endsAt <= now then
            dropHold(token)
        else
            return true
        end
    end
    return false
end

function interrupts.watch(track: any, endsAt: any)
    if not track then
        return
    end
    pruneHolds(os.clock())
    local token = {}
    holds[token] = endsAt
    local startedAt = os.clock()
    local expected = track.Length / math.max(track.Speed, 0.01)
    local gen = generation
    local connection = track.Stopped:Once(function()
        if gen ~= generation then
            return
        end
        holds[token] = nil
        holdConnections[token] = nil
        if os.clock() - startedAt < expected - INTERRUPT_TOLERANCE and not holdsRemain() then
            block.cancel()
        end
    end)
    if gen == generation then
        holdConnections[token] = connection
    end
end

function interrupts.clear()
    for _, connection in holdConnections do
        connection:Disconnect()
    end
    table.clear(holdConnections)
    table.clear(holds)
end


local consecutivePunches = {}
local followers = {}

function consecutivePunches.unfollow(character: any)
    local connections = followers[character]
    if not connections then
        return
    end
    followers[character] = nil
    for _, connection in connections do
        connection:Disconnect()
    end
end

function consecutivePunches.active()
    return next(followers) ~= nil
end

function consecutivePunches.follow(character: any, barrage: any, track: any, notBefore: any, lifetime: any)
    consecutivePunches.unfollow(character)
    local connections = {}
    followers[character] = connections
    local gen = generation
    local finish: any
    finish = function()
        if gen ~= generation or followers[character] ~= connections then
            return
        end
        consecutivePunches.unfollow(character)
        rotate.release(character)
        block.release()
    end
    table.insert(connections, character:GetAttributeChangedSignal(barrage.endAttribute):Connect(function()
        if os.clock() >= notBefore then
            finish()
        end
    end))
    table.insert(connections, track.Stopped:Once(finish))
    task.delay(lifetime + HOLD_PADDING, function()
        if gen == generation and followers[character] == connections then
            consecutivePunches.unfollow(character)
        end
    end)
end

function consecutivePunches.stop()
    for character in followers do
        consecutivePunches.unfollow(character)
    end
end


local lethalWhirlwindStream = {}
local streamFollowers = {}

function lethalWhirlwindStream.unfollow(character: any)
    local connections = streamFollowers[character]
    if not connections then
        return
    end
    streamFollowers[character] = nil
    for _, connection in connections do
        connection:Disconnect()
    end
end

function lethalWhirlwindStream.follow(character: any, stream: any, track: any, lifetime: any)
    lethalWhirlwindStream.unfollow(character)
    local connections = {}
    streamFollowers[character] = connections
    local gen = generation
    local started = false
    local finish: any
    finish = function()
        if gen ~= generation or streamFollowers[character] ~= connections then
            return
        end
        lethalWhirlwindStream.unfollow(character)
        rotate.release(character)
        block.release()
    end
    local followUp: any
    followUp = function(sequel: any)
        started = true
        table.insert(connections, sequel.Stopped:Once(function()
            task.delay(stream.settle, finish)
        end))
    end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
    if animator then
        for _, playing in animator:GetPlayingAnimationTracks() do
            if playing.Animation.AnimationId == stream.followUp then
                followUp(playing)
            end
        end
        table.insert(connections, animator.AnimationPlayed:Connect(function(played: any)
            if played.Animation.AnimationId == stream.followUp then
                followUp(played)
            end
        end))
    end
    table.insert(connections, track.Stopped:Once(function()
        task.delay(stream.settle, function()
            if not started then
                finish()
            end
        end)
    end))
    task.delay(lifetime + HOLD_PADDING, function()
        if gen == generation and streamFollowers[character] == connections then
            lethalWhirlwindStream.unfollow(character)
        end
    end)
end

function lethalWhirlwindStream.stop()
    for character in streamFollowers do
        rotate.release(character)
        lethalWhirlwindStream.unfollow(character)
    end
end


local bindingCloth = {}
local clothFollowers = {}

function bindingCloth.unfollow(character: any)
    local connections = clothFollowers[character]
    if not connections then
        return
    end
    clothFollowers[character] = nil
    for _, connection in connections do
        connection:Disconnect()
    end
end

function bindingCloth.follow(character: any, cloth: any, track: any, lifetime: any)
    bindingCloth.unfollow(character)
    local connections = {}
    clothFollowers[character] = connections
    local gen = generation
    local grabbed = false
    local finish: any
    finish = function(counter: any)
        if gen ~= generation or clothFollowers[character] ~= connections then
            return
        end
        bindingCloth.unfollow(character)
        rotate.release(character)
        if counter then
            block.release()
        else
            block.cancel()
        end
    end
    local onGrab: any
    onGrab = function()
        grabbed = true
        finish(false)
    end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
    if animator then
        for _, playing in animator:GetPlayingAnimationTracks() do
            if playing.Animation.AnimationId == cloth.followUp then
                onGrab()
                return
            end
        end
        table.insert(connections, animator.AnimationPlayed:Connect(function(played: any)
            if played.Animation.AnimationId == cloth.followUp then
                onGrab()
            end
        end))
    end
    table.insert(connections, track.Stopped:Once(function()
        task.delay(cloth.settle, function()
            if not grabbed then
                finish(true)
            end
        end)
    end))
    task.delay(lifetime + HOLD_PADDING, function()
        if gen == generation and clothFollowers[character] == connections then
            bindingCloth.unfollow(character)
        end
    end)
end

function bindingCloth.stop()
    for character in clothFollowers do
        rotate.release(character)
        bindingCloth.unfollow(character)
    end
end


local stopFollowers: any


stopFollowers = function()
    consecutivePunches.stop()
    lethalWhirlwindStream.stop()
    bindingCloth.stop()
end

local applyReaction: any

applyReaction = function(record: any)
    local character = record.character
    if pendingReactions[character] ~= record then
        return
    end
    pendingReactions[character] = nil
    if record.token ~= generation or not running then
        return
    end
    local c = CONFIG.AutoBlock
    if not c.Enabled then
        return
    end
    local me = aliveCharacter()
    if not me then
        return
    end
    local now = os.clock()
    local holdSeconds = record.endsAt - now
    if c.Humanize then
        local jitterAmount = math.max(tonumber(c.HoldJitter) or 0, 0)
        holdSeconds += Human.jitter(jitterAmount) + Human.range(0.01, 0.05)
    end
    holdSeconds = math.max(0.05, holdSeconds)
    local move = record.move
    local held = block.hold(holdSeconds)
    stats.reactions += 1
    stats.lastReactionMs = math.floor(math.max(0, now - record.detectedAt) * 1000 + 0.5)
    stats.lastKind = move.kind or "unknown"
    if held then
        stats.blocks += 1
        autoM1.remember(character)
    end
    if move.barrage then
        consecutivePunches.follow(character, move.barrage, record.track, now + move.barrage.minimum, record.endsAt - now)
    end
    if move.stream then
        lethalWhirlwindStream.follow(character, move.stream, record.track, record.endsAt - now)
    end
    if move.cloth then
        bindingCloth.follow(character, move.cloth, record.track, record.endsAt - now)
    end
    if not (move.barrage or move.stream or move.cloth) then
        interrupts.watch(record.track, record.endsAt)
    end
    local hook = AutoBlock.onBlocked
    if held and hook then
        pcall(hook, character, move)
    end
end

local onThreat: any

onThreat = function(character: any, move: any, hitAt: any, endsAt: any, track: any)
    local c = CONFIG.AutoBlock
    if not (running and c.Enabled) then
        return
    end
    local me = aliveCharacter()
    if not me then
        return
    end
    if not block.canBlock(me) then
        return
    end
    local turned, failure = pcall(rotate.face, character, (move.dash or move.barrage or move.stream or move.cloth) and endsAt or hitAt + HOLD_PADDING)
    if not turned then
        warn("AutoBlock: rotation failed (" .. tostring(failure) .. ")")
    end
    if c.Humanize and Human.chance(c.MissChance) then
        return
    end
    local active = pendingReactions[character]
    if active then
        active.endsAt = math.max(active.endsAt, endsAt)
        active.hitAt = math.max(active.hitAt, hitAt)
        active.move = move
        active.track = track
        if block.isPressed() then
            applyReaction(active)
        end
        return
    end
    local now = Human.now()
    local delay = 0
    if not block.isPressed() and c.Humanize then
        delay = Human.reactionDelay(c.ReactionMin, c.ReactionMax, {
            slowChance = c.SlowChance,
            slowExtra = c.SlowExtraMax,
            scale = c.rescale,
        })
    end
    delay = tonumber(delay) or 0
    if delay < 0 then
        delay = 0
    end
    local limit = math.max(0, hitAt - now - 0.015)
    if delay > limit then
        delay = limit
    end
    local record = {
        token = generation,
        character = character,
        move = move,
        hitAt = hitAt,
        endsAt = endsAt,
        track = track,
        detectedAt = now,
    }
    pendingReactions[character] = record
    if delay <= 0 then
        applyReaction(record)
    else
        task.delay(delay, function()
            applyReaction(record)
        end)
    end
end

local onReaction: any

onReaction = function()
    if not running or not CONFIG.AutoBlock.Enabled then
        return
    end
    if consecutivePunches.active() then
        return
    end
    lethalWhirlwindStream.stop()
    bindingCloth.stop()
    block.release()
end


local suspend: any


suspend = function()
    generation += 1
    table.clear(pendingReactions)
    blockedAttacker = nil
    interrupts.clear()
    stopFollowers()
    block.cancel()
    rotate.setEnabled(false)
    physics.stop()
end

local resolveRotateMethod: any

resolveRotateMethod = function(value: any)
    return constructors[value] and value or rotate.methods[1]
end

local applyRuntimeState: any

applyRuntimeState = function()
    if not running then
        return
    end
    local c = CONFIG.AutoBlock
    local enabled = c.Enabled and true or false
    if enabled ~= observedEnabled then
        observedEnabled = enabled
        if not enabled then
            suspend()
        end
    end
    if not enabled then
        physics.stop()
        if rotateEnabled then
            rotate.setEnabled(false)
        end
        return
    end
    physics.start()
    local wantMethod = resolveRotateMethod(c.rotateMethod)
    if selectedMethod ~= wantMethod then
        rotate.setMethod(wantMethod)
    end
    local wantRotate = c.rotate and true or false
    if rotateEnabled ~= wantRotate or (wantRotate and not session) then
        rotate.setEnabled(wantRotate)
    end
end

function AutoBlock.start()
    if running then
        return
    end
    AutoBlock.config = CONFIG.AutoBlock
    running = true
    generation += 1
    table.clear(pendingReactions)
    blockedAttacker = nil
    interrupts.clear()
    stopFollowers()
    rotate.stop()
    observedEnabled = CONFIG.AutoBlock.Enabled and true or false
    syncConnection = RunService.Heartbeat:Connect(function()
        applyRuntimeState()
    end)
    applyRuntimeState()
    threats.start({onThreat = onThreat})
    reaction.start(onReaction)
    block.start()
end

function AutoBlock.stop()
    if not running then
        return
    end
    running = false
    generation += 1
    table.clear(pendingReactions)
    blockedAttacker = nil
    observedEnabled = false
    if syncConnection then
        syncConnection:Disconnect()
        syncConnection = nil
    end
    threats.stop()
    reaction.stop()
    stopFollowers()
    interrupts.clear()
    block.stop()
    rotate.stop()
    physics.stop()
end

function AutoBlock.setEnabled(value: any)
    local on = value and true or false
    AutoBlock.config = CONFIG.AutoBlock
    CONFIG.AutoBlock.Enabled = on
    if on and not running then
        AutoBlock.start()
        return
    end
    if running then
        applyRuntimeState()
    elseif not on then
        physics.stop()
    end
end

function AutoBlock.isEnabled()
    return CONFIG.AutoBlock.Enabled == true
end

function AutoBlock.setHumanize(value: any)
    CONFIG.AutoBlock.Humanize = value and true or false
end

function AutoBlock.getStats()
    return {
        blocks = stats.blocks,
        reactions = stats.reactions,
        lastReactionMs = stats.lastReactionMs,
        lastKind = stats.lastKind,
    }
end


block.onReacted = autoM1.react

AutoBlock.config = CONFIG.AutoBlock
AutoBlock.block = block
AutoBlock.rotate = rotate
AutoBlock.moves = moves
AutoBlock.physics = physics
AutoBlock.dashAt = dashAt
AutoBlock.dashSource = dashSource
AutoBlock.decisions = decisions
AutoBlock.onBlocked = nil

SSF.AutoBlock = AutoBlock
