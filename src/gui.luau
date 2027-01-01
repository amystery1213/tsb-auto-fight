-- Gui: blackflash-style control panel for SigmaAndSkibidi Fights
local Gui: any = {}

local PAL: {[string]: any} = {
	Base = Color3.fromRGB(8, 9, 12),
	BaseDeep = Color3.fromRGB(5, 6, 8),
	Surface = Color3.fromRGB(15, 17, 22),
	SurfaceHi = Color3.fromRGB(21, 23, 30),
	SurfaceTop = Color3.fromRGB(28, 31, 40),
	PanelTint = Color3.fromRGB(23, 15, 19),
	Raised = Color3.fromRGB(24, 27, 34),
	RaisedHover = Color3.fromRGB(34, 37, 47),
	Accent = Color3.fromRGB(255, 45, 63),
	AccentHover = Color3.fromRGB(255, 92, 102),
	AccentSoft = Color3.fromRGB(255, 130, 136),
	AccentDeep = Color3.fromRGB(158, 18, 34),
	AccentTint = Color3.fromRGB(40, 14, 19),
	Ember = Color3.fromRGB(255, 122, 61),
	Text = Color3.fromRGB(242, 239, 235),
	Muted = Color3.fromRGB(156, 158, 170),
	Dim = Color3.fromRGB(118, 122, 138),
	Stroke = Color3.fromRGB(43, 46, 58),
	StrokeSoft = Color3.fromRGB(26, 28, 37),
	Edge = Color3.fromRGB(38, 42, 55),
	Success = Color3.fromRGB(92, 220, 160),
	White = Color3.fromRGB(255, 255, 255),
}

local FONT_HEAD: any = "__ssf_head"
local FONT_BODY: any = "__ssf_body"
local FONT_BOLD: any = "__ssf_bold"

local RAJDHANI: any = (function(): Enum.Font?
	local ok, item = pcall(function()
		local enumAny: any = Enum.Font
		if enumAny.Rajdhani ~= nil then
			return enumAny.Rajdhani
		end
		return enumAny:FromName("Rajdhani")
	end)
	if ok and typeof(item) == "EnumItem" then
		return item :: Enum.Font
	end
	return nil
end)()

local resolveFont: any

resolveFont = function(marker: string): (Enum.Font, Enum.FontWeight?)
	if RAJDHANI ~= nil then
		if marker == FONT_HEAD then
			return RAJDHANI, Enum.FontWeight.SemiBold
		elseif marker == FONT_BOLD then
			return RAJDHANI, Enum.FontWeight.Bold
		end
		return RAJDHANI, Enum.FontWeight.Regular
	end
	if marker == FONT_HEAD then
		return Enum.Font.Oswald, nil
	elseif marker == FONT_BOLD then
		return Enum.Font.GothamBold, nil
	end
	return Enum.Font.Gotham, nil
end

local TWEEN_PRESS: any = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TWEEN_UP: any = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TWEEN_FAST: any = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TWEEN_MED: any = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TWEEN_PAGE: any = TweenInfo.new(0.22, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out)
local TWEEN_NAV: any = TweenInfo.new(0.24, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out)

local PAGE_ORDER: any = { home = 1, main = 2, block = 3, brain = 4, extras = 5, settings = 6 }
local PAGE_Y: any = { home = 32, main = 74, block = 116, brain = 158, extras = 200, settings = 242 }

local KEY_LABELS: any = {
	MouseButton1 = "LMB",
	MouseButton2 = "RMB",
	MouseButton3 = "MMB",
	RightControl = "R-CTRL",
	LeftControl = "L-CTRL",
	RightAlt = "R-ALT",
	LeftAlt = "L-ALT",
	Backquote = "backtick",
	Backspace = "BKSP",
	CapsLock = "CAPS",
	PageUp = "PGUP",
	PageDown = "PGDN",
	Insert = "INS",
	Delete = "DEL",
	Home = "HOME",
	End = "END",
	Return = "ENTER",
	KeypadEnter = "KP ENTER",
}

local TARGET_NAMES: any = {
	Toggle = "Toggle Engine",
	Gui = "Show / Hide GUI",
	AutoBlock = "Auto Block",
}

local RESERVED_KEYS: any = {
	[Enum.KeyCode.Unknown] = true,
	[Enum.KeyCode.Escape] = true,
	[Enum.KeyCode.F] = true,
	[Enum.KeyCode.LeftShift] = true,
	[Enum.KeyCode.RightShift] = true,
}

local keyLabel: any

keyLabel = function(name: any): string
	if type(name) ~= "string" or name == "" then
		return "--"
	end
	local mapped: any = KEY_LABELS[name]
	if mapped then
		return mapped
	end
	return name
end

local targetName: any

targetName = function(target: string): string
	return TARGET_NAMES[target] or target
end

local pingMilliseconds: any

pingMilliseconds = function(): number
	local pingItem: any = nil
	local okStats, perf = pcall(function()
		return (Stats :: any).PerformanceStats
	end)
	if okStats and perf then
		pingItem = perf.Ping or perf.NetworkPingStat
	end
	if pingItem then
		local okRead, value = pcall(function()
			return pingItem:GetValue()
		end)
		if okRead then
			local n: any = tonumber(value)
			if n then
				return math.max(0, math.floor(n + 0.5))
			end
		end
	end
	return 0
end

local pingColor: any

pingColor = function(ms: number): Color3
	if ms <= 0 then
		return PAL.Dim
	end
	if ms <= 65 then
		return PAL.Success
	end
	if ms <= 130 then
		return PAL.Ember
	end
	return PAL.Accent
end

local pingText: any

pingText = function(ms: number): string
	if ms <= 0 then
		return "-- ms"
	end
	return string.format("%d ms", ms)
end

local formatReward: any

formatReward = function(value: any): string
	local n: any = tonumber(value) or 0
	if math.abs(n) < 0.005 then
		n = 0
	end
	return string.format("%+.2f", n)
end

local formatCount: any

formatCount = function(value: any): string
	local n: any = tonumber(value) or 0
	if math.abs(n) >= 1000000 then
		return string.format("%.2fM", n / 1000000)
	end
	if math.abs(n) >= 10000 then
		return string.format("%.1fK", n / 1000)
	end
	return tostring(math.floor(n + 0.5))
end

local roundValue: any

roundValue = function(value: any): number
	local n: any = tonumber(value) or 0
	if n >= 0 then
		return math.floor(n + 0.5)
	end
	return -math.floor(-n + 0.5)
end

local truncate: any

truncate = function(text: string, limit: number): string
	if #text <= limit then
		return text
	end
	return string.sub(text, 1, math.max(0, limit - 3)) .. "..."
end

local new: any

new = function(className: string, props: any?, parent: Instance?): any
	local inst: any = Instance.new(className)
	local target: any = parent
	if props then
		local hasWeight: any = props.FontWeight ~= nil
		for k, v in pairs(props) do
			if k ~= "Parent" then
				if k == "Font" and type(v) == "string" then
					local font, weight = resolveFont(v)
					local okFont: any = pcall(function()
						inst.Font = font
					end)
					if not okFont then
						pcall(function()
							inst.Font = Enum.Font.SourceSans
						end)
					end
					if weight ~= nil and not hasWeight then
						pcall(function()
							inst.FontWeight = weight
						end)
					end
				else
					local ok: any = pcall(function()
						inst[k] = v
					end)
					if not ok then
						pcall(function()
							inst[k] = nil
						end)
					end
				end
			end
		end
		if target == nil and props.Parent ~= nil then
			target = props.Parent
		end
	end
	if target ~= nil then
		inst.Parent = target
	end
	return inst
end

local rounded: any

rounded = function(inst: Instance, radius: number): any
	return new("UICorner", { CornerRadius = UDim.new(0, radius) }, inst)
end

local stroke: any

stroke = function(inst: Instance, color: Color3, thickness: number?, transparency: number?): any
	return new("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = color,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
	}, inst)
end

local paintGradient: any

paintGradient = function(inst: Instance, colorA: Color3, colorB: Color3, rotation: number?): any
	return new("UIGradient", {
		Color = ColorSequence.new(colorA, colorB),
		Rotation = rotation or 0,
	}, inst)
end

local padding: any

padding = function(inst: Instance, left: number, right: number, top: number?, bottom: number?): any
	return new("UIPadding", {
		PaddingLeft = UDim.new(0, left),
		PaddingRight = UDim.new(0, right),
		PaddingTop = UDim.new(0, top or 0),
		PaddingBottom = UDim.new(0, bottom or 0),
	}, inst)
end

local makeLabel: any

makeLabel = function(props: any?): any
	local base: {[string]: any} = {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Font = FONT_BODY,
		Text = "",
		TextColor3 = PAL.Text,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 5,
	}
	if props then
		for k, v in pairs(props) do
			base[k] = v
		end
	end
	return new("TextLabel", base)
end

local makeButton: any

makeButton = function(props: any?): any
	local base: {[string]: any} = {
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Font = FONT_BODY,
		Text = "",
		TextColor3 = PAL.Text,
		TextSize = 12,
		ZIndex = 5,
	}
	if props then
		for k, v in pairs(props) do
			base[k] = v
		end
	end
	return new("TextButton", base)
end

local track: any

track = function(ctx: any, signal: any, callback: any): any
	local connection: any = signal:Connect(callback)
	ctx.connections[#ctx.connections + 1] = connection
	return connection
end

local addRefresher: any

addRefresher = function(ctx: any, fn: any)
	ctx.refreshers[#ctx.refreshers + 1] = fn
end

local addSheen: any

addSheen = function(ctx: any, parent: Instance, zIndex: number, radius: number): any
	local sheen: any = new("Frame", {
		Name = "Sheen",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(1, 1),
		Size = UDim2.new(1, -2, 1, -2),
		ZIndex = zIndex,
	}, parent)
	rounded(sheen, math.max(1, radius - 2))
	local sheenGradient: any = new("UIGradient", {
		Offset = Vector2.new(-0.9, 0),
		Rotation = 115,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.34, 1),
			NumberSequenceKeypoint.new(0.5, 0.974),
			NumberSequenceKeypoint.new(0.66, 1),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, sheen)
	ctx.sheens[#ctx.sheens + 1] = sheenGradient
	return sheen
end

local makePanel: any

makePanel = function(ctx: any, parent: Instance, x: number, y: number, w: number, h: number, opts: any?): any
	opts = opts or {}
	local tinted: any = opts.tinted == true
	local radius: any = opts.radius or 8
	local zIndex: any = opts.zIndex or 1
	local frame: any = new("Frame", {
		Name = opts.name or "Panel",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		ZIndex = zIndex,
	}, parent)
	rounded(frame, radius)
	stroke(frame, PAL.Edge, 1)
	if tinted then
		paintGradient(frame, Color3.fromRGB(54, 21, 28), Color3.fromRGB(10, 10, 14), 90)
	else
		paintGradient(frame, Color3.fromRGB(35, 39, 52), Color3.fromRGB(13, 15, 21), 90)
	end
	addSheen(ctx, frame, zIndex + 1, radius)
	new("Frame", {
		Name = "Gloss",
		Active = false,
		BackgroundColor3 = PAL.White,
		BackgroundTransparency = 0.86,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(1, 1),
		Size = UDim2.new(1, -2, 0, 1),
		ZIndex = zIndex + 2,
	}, frame)
	return frame
end

local addRail: any

addRail = function(parent: Instance, height: number): any
	local rail: any = new("Frame", {
		Name = "Rail",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(3, height),
		ZIndex = 4,
	}, parent)
	paintGradient(rail, PAL.AccentHover, PAL.AccentDeep, 90)
	return rail
end

local addDivider: any

addDivider = function(parent: Instance, x: number, y: number, w: number, color: Color3?): any
	return new("Frame", {
		Name = "Divider",
		Active = false,
		BackgroundColor3 = color or PAL.StrokeSoft,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, 1),
		ZIndex = 4,
	}, parent)
end

local makeVectorIcon: any

makeVectorIcon = function(parent: Instance, size: number, id: string, zIndex: number?, color: Color3?): any
	local root: any = new("Frame", {
		Name = "VectorIcon_" .. id,
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(size, size),
		ZIndex = zIndex or 5,
	}, parent)
	local scale: any = size / 24
	local z: any = zIndex or 5
	local parts: any = {}
	local add: any
	add = function(cx: number, cy: number, w: number, h: number, rot: number?, radius: number?)
		local part: any = new("Frame", {
			Name = "Part",
			Active = false,
			BackgroundColor3 = color or PAL.Muted,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(cx * scale, cy * scale),
			Size = UDim2.fromOffset(math.max(1, w * scale), math.max(1, h * scale)),
			Rotation = rot or 0,
			ZIndex = z + 1,
		}, root)
		if radius and radius > 0 then
			rounded(part, math.max(1, radius * scale))
		end
		parts[#parts + 1] = part
		return part
	end
	local polar: any
	polar = function(cx: number, cy: number, dist: number, angleDeg: number, w: number, h: number)
		local rad: any = math.rad(angleDeg)
		add(cx + math.cos(rad) * dist, cy + math.sin(rad) * dist, w, h, angleDeg, 0.8)
	end

	if id == "home" then
		add(8.0, 7.6, 10.8, 2.0, -41, 1.0)
		add(16.0, 7.6, 10.8, 2.0, 41, 1.0)
		add(6.0, 15.0, 2.0, 9.6, 0, 1.0)
		add(18.0, 15.0, 2.0, 9.6, 0, 1.0)
		add(12.0, 19.5, 14.0, 2.0, 0, 1.0)
		add(12.0, 16.2, 2.4, 6.6, 0, 1.0)
	elseif id == "main" then
		add(12.0, 6.0, 12.0, 2.0, 0, 1.0)
		add(12.0, 18.0, 12.0, 2.0, 0, 1.0)
		add(6.0, 12.0, 2.0, 12.0, 0, 1.0)
		add(18.0, 12.0, 2.0, 12.0, 0, 1.0)
		add(12.0, 2.4, 2.0, 2.6, 0, 0.8)
		add(12.0, 21.6, 2.0, 2.6, 0, 0.8)
		add(2.4, 12.0, 2.6, 2.0, 0, 0.8)
		add(21.6, 12.0, 2.6, 2.0, 0, 0.8)
		add(12.0, 12.0, 3.8, 3.8, 45, 1.0)
	elseif id == "block" then
		add(12.0, 4.6, 9.6, 2.0, 0, 1.0)
		add(7.0, 6.55, 4.6, 2.0, -58.4, 1.0)
		add(17.0, 6.55, 4.6, 2.0, 58.4, 1.0)
		add(5.8, 12.4, 2.0, 8.0, 0, 1.0)
		add(18.2, 12.4, 2.0, 8.0, 0, 1.0)
		add(8.9, 18.5, 8.0, 2.0, 38.9, 1.0)
		add(15.1, 18.5, 8.0, 2.0, -38.9, 1.0)
		add(10.5, 13.3, 3.2, 2.0, 50.7, 0.8)
		add(13.4, 11.9, 6.6, 2.0, -51.3, 0.8)
	elseif id == "brain" then
		add(12.1, 7.2, 11.9, 1.8, 3.9, 0.9)
		add(9.1, 12.2, 12.3, 1.8, 61.8, 0.9)
		add(15.0, 12.6, 11.7, 1.8, -59.0, 0.9)
		add(6.2, 6.8, 4.8, 4.8, 0, 2.4)
		add(18.0, 7.6, 4.4, 4.4, 0, 2.2)
		add(12.0, 17.6, 5.0, 5.0, 0, 2.5)
	elseif id == "settings" then
		for index = 0, 7 do
			polar(12.0, 12.0, 7.9, index * 45, 3.0, 3.2)
		end
		add(12.0, 12.0, 12.8, 12.8, 0, 6.4)
		add(12.0, 12.0, 6.2, 6.2, 0, 3.1)
		add(12.0, 12.0, 2.8, 2.8, 0, 1.4)
	elseif id == "extras" then
		add(10.2, 4.8, 3.0, 5.4, 0, 1.0)
		add(12.0, 2.6, 6.6, 1.8, 0, 0.9)
		add(7.9, 12.75, 11.5, 2.0, -66.3, 1.0)
		add(16.1, 12.75, 11.5, 2.0, 66.3, 1.0)
		add(12.0, 19.6, 10.6, 2.0, 0, 1.0)
		add(12.0, 15.2, 7.8, 1.6, 0, 0.8)
		add(10.6, 11.6, 1.8, 1.8, 0, 0.9)
		add(13.8, 13.2, 1.4, 1.4, 0, 0.7)
		add(20.3, 5.2, 1.4, 4.6, 0, 0.7)
		add(20.3, 5.2, 4.6, 1.4, 0, 0.7)
	else
		add(12.0, 12.0, 8.0, 8.0, 0, 2.0)
	end

	local setColor: any

	setColor = function(c: Color3)
		for index = 1, #parts do
			parts[index].BackgroundColor3 = c
		end
	end

	return { root = root, parts = parts, setColor = setColor }
end

local makeIcon: any

makeIcon = function(parent: Instance, x: number, y: number, size: number, text: string, accent: boolean, radius: number?): any
	local frame: any = new("Frame", {
		Name = "Icon",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(size, size),
		ZIndex = 5,
	}, parent)
	rounded(frame, radius or 8)
	stroke(frame, accent and PAL.AccentHover or PAL.AccentDeep, 1)
	if accent then
		paintGradient(frame, PAL.AccentHover, PAL.AccentDeep, 90)
	else
		paintGradient(frame, Color3.fromRGB(58, 18, 26), PAL.BaseDeep, 90)
	end
	makeLabel({
		Parent = frame,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		Font = FONT_HEAD,
		Text = text,
		TextColor3 = accent and PAL.Text or PAL.AccentSoft,
		TextSize = math.floor(size * 0.42),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 7,
	})
	return frame
end

local attachPress: any

attachPress = function(ctx: any, button: any): any
	local scale: any = new("UIScale", { Scale = 1 }, button)
	track(ctx, button.MouseButton1Down, function()
		TweenService:Create(scale, TWEEN_PRESS, { Scale = 0.955 }):Play()
	end)
	track(ctx, button.MouseButton1Up, function()
		TweenService:Create(scale, TWEEN_UP, { Scale = 1 }):Play()
	end)
	track(ctx, button.MouseLeave, function()
		TweenService:Create(scale, TWEEN_UP, { Scale = 1 }):Play()
	end)
	return scale
end
local makeSwitch: any
makeSwitch = function(ctx: any, parent: Instance, x: number, y: number, opts: any?): any
	opts = opts or {}
	local w: any = opts.w or 68
	local h: any = opts.h or 32
	local knobSize: any = opts.knob or (h - 6)
	local offX: any = opts.offX or 3
	local onX: any = opts.onX or (w - knobSize - 3)
	local zIndex: any = opts.zIndex or 5
	local on: any = opts.on == true
	local hover: any = false

	local button: any = makeButton({
		Parent = parent,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = PAL.SurfaceHi,
		BackgroundTransparency = 0,
		ZIndex = zIndex,
		Text = "",
	})
	rounded(button, h / 2)
	local buttonStroke: any = stroke(button, PAL.Stroke, 1)
	local knob: any = new("Frame", {
		Name = "Knob",
		BackgroundColor3 = PAL.Text,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(offX, 3),
		Size = UDim2.fromOffset(knobSize, knobSize),
		ZIndex = zIndex + 2,
	}, button)
	rounded(knob, knobSize / 2)
	paintGradient(knob, PAL.White, Color3.fromRGB(206, 208, 216), 90)
	attachPress(ctx, button)

	local apply: any

	apply = function(animate: boolean)
		local bgColor: any = PAL.SurfaceHi
		local strokeColor: any = PAL.Stroke
		local knobColor: any = PAL.Muted
		if on then
			bgColor = hover and PAL.AccentHover or PAL.Accent
			strokeColor = hover and PAL.Text or PAL.AccentHover
			knobColor = PAL.Text
		else
			bgColor = hover and PAL.SurfaceTop or PAL.SurfaceHi
			strokeColor = hover and PAL.Muted or PAL.Stroke
			knobColor = PAL.Muted
		end
		local knobPos: any = UDim2.fromOffset(on and onX or offX, (h - knobSize) / 2)
		if animate then
			TweenService:Create(button, TWEEN_MED, { BackgroundColor3 = bgColor, BackgroundTransparency = 0 }):Play()
			TweenService:Create(buttonStroke, TWEEN_MED, { Color = strokeColor }):Play()
			TweenService:Create(knob, TWEEN_MED, { Position = knobPos, BackgroundColor3 = knobColor }):Play()
		else
			button.BackgroundColor3 = bgColor
			button.BackgroundTransparency = 0
			buttonStroke.Color = strokeColor
			knob.Position = knobPos
			knob.BackgroundColor3 = knobColor
		end
	end

	apply(false)

	track(ctx, button.MouseEnter, function()
		hover = true
		apply(true)
	end)
	track(ctx, button.MouseLeave, function()
		hover = false
		apply(true)
	end)
	track(ctx, button.Activated, function()
		on = not on
		apply(true)
		if opts.onChanged then
			opts.onChanged(on)
		end
	end)

	return {
		button = button,
		stroke = buttonStroke,
		knob = knob,
		get = function(): boolean
			return on
		end,
		set = function(value: any, animate: any)
			local nextValue: any = value == true
			if nextValue == on then
				return
			end
			on = nextValue
			apply(animate == true)
		end,
	}
end

local makeMiniToggle: any

makeMiniToggle = function(ctx: any, parent: Instance, x: number, y: number, width: number, text: string, subText: string?, getter: any, setter: any, opts: any?): any
	opts = opts or {}
	local compact: any = opts.compact == true
	local rootHeight: any = opts.height or (compact and 22 or 27)
	local root: any = new("Frame", {
		Name = opts.name or "MiniToggle",
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(width, rootHeight),
		ZIndex = 5,
	}, parent)

	local swW: any = opts.switchW or (compact and 40 or 44)
	local swH: any = opts.switchH or (compact and 20 or 22)
	local knob: any = opts.knob or (compact and 14 or 16)
	local sw: any = makeSwitch(ctx, root, 0, compact and 1 or 0, {
		w = swW,
		h = swH,
		knob = knob,
		offX = 3,
		onX = swW - 3 - knob,
		on = getter() == true,
		zIndex = 6,
		onChanged = function(on: boolean)
			setter(on)
		end,
	})

	local labelX: any = swW + 8
	local labelTop: any = compact and 2 or 0
	local labelButton: any = makeButton({
		Parent = root,
		Position = UDim2.fromOffset(labelX, labelTop),
		Size = UDim2.fromOffset(math.max(10, width - labelX), compact and 14 or 13),
		Font = FONT_BOLD,
		Text = text,
		TextColor3 = PAL.Text,
		TextSize = opts.labelSize or 10,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 6,
	})
	if subText and subText ~= "" then
		makeLabel({
			Parent = root,
			Position = UDim2.fromOffset(labelX, labelTop + 12),
			Size = UDim2.fromOffset(math.max(10, width - labelX), 12),
			Font = FONT_BODY,
			Text = subText,
			TextColor3 = PAL.Dim,
			TextSize = 8,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 6,
		})
	end

	local toggleFromLabel: any

	toggleFromLabel = function()
		local nextValue: any = not (getter() == true)
		setter(nextValue)
		sw.set(nextValue, true)
	end
	track(ctx, labelButton.Activated, toggleFromLabel)
	track(ctx, labelButton.MouseEnter, function()
		labelButton.TextColor3 = PAL.AccentSoft
	end)
	track(ctx, labelButton.MouseLeave, function()
		labelButton.TextColor3 = PAL.Text
	end)

	local refresh: any

	refresh = function()
		sw.set(getter() == true, false)
	end
	addRefresher(ctx, refresh)

	return { root = root, switch = sw, refresh = refresh }
end

local makeSlider: any

makeSlider = function(ctx: any, parent: Instance, x: number, y: number, w: number, opts: any?): any
	opts = opts or {}
	local minValue: any = tonumber(opts.min) or 0
	local maxValue: any = tonumber(opts.max) or 1
	if maxValue <= minValue then
		maxValue = minValue + 1
	end
	local step: any = tonumber(opts.step) or ((maxValue - minValue) / 100)
	if step <= 0 then
		step = (maxValue - minValue) / 100
	end
	local labelH: any = opts.labelH or 12
	local height: any = opts.height or 28
	local stageH: any = opts.stageH or (height - labelH)
	local labelSize: any = opts.labelSize or 8
	local valueSize: any = opts.valueSize or 12
	local knobSize: any = opts.knob or 12
	local valueW: any = opts.valueW or 82

	local root: any = new("Frame", {
		Name = opts.name or "Slider",
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, height),
		ZIndex = 5,
	}, parent)

	makeLabel({
		Parent = root,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(math.max(20, w - valueW - 4), labelH + 2),
		Font = FONT_BOLD,
		Text = string.upper(tostring(opts.label or "")),
		TextColor3 = PAL.Dim,
		TextSize = labelSize,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 6,
	})
	local valueLabel: any = makeLabel({
		Parent = root,
		Position = UDim2.fromOffset(w - valueW, -1),
		Size = UDim2.fromOffset(valueW, labelH + 2),
		Font = FONT_HEAD,
		Text = "",
		TextColor3 = PAL.AccentSoft,
		TextSize = valueSize,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 6,
	})

	local stage: any = new("Frame", {
		Name = "Stage",
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, labelH),
		Size = UDim2.fromOffset(w, stageH),
		ZIndex = 6,
	}, root)
	local trackY: any = math.floor((stageH - 4) / 2)
	local trackBar: any = new("Frame", {
		Name = "Track",
		Active = false,
		BackgroundColor3 = PAL.SurfaceHi,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, trackY),
		Size = UDim2.fromOffset(w, 4),
		ZIndex = 6,
	}, stage)
	rounded(trackBar, 2)
	local fill: any = new("Frame", {
		Name = "Fill",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, trackY),
		Size = UDim2.fromOffset(0, 4),
		ZIndex = 7,
	}, stage)
	rounded(fill, 2)
	paintGradient(fill, PAL.AccentHover, PAL.AccentDeep, 0)
	local knob: any = new("Frame", {
		Name = "Knob",
		Active = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(knobSize, knobSize),
		ZIndex = 8,
	}, stage)
	rounded(knob, knobSize / 2)
	paintGradient(knob, PAL.White, Color3.fromRGB(206, 208, 216), 90)

	local hit: any = makeButton({
		Parent = stage,
		Position = UDim2.fromOffset(0, -2),
		Size = UDim2.fromOffset(w, stageH + 4),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 10,
	})

	local clampValue: any

	clampValue = function(v: number): number
		return math.clamp(v, minValue, maxValue)
	end
	local snap: any
	snap = function(v: number): number
		local snapped: any = math.floor((clampValue(v) - minValue) / step + 0.5) * step + minValue
		return clampValue(snapped)
	end
	local formatValue: any
	formatValue = function(v: number): string
		if opts.format then
			return tostring(opts.format(v))
		end
		return tostring(v)
	end

	local value: any = snap(tonumber(opts.value) or minValue)
	local paint: any
	paint = function()
		local fraction: any = (value - minValue) / (maxValue - minValue)
		fill.Size = UDim2.new(fraction, 0, 0, 4)
		knob.Position = UDim2.new(fraction, 0, 0.5, 0)
		valueLabel.Text = formatValue(value)
	end
	paint()

	local dragging: any = false
	local setFromPointer: any
	setFromPointer = function(pointerX: number)
		local absX: any = hit.AbsolutePosition.X
		local absW: any = hit.AbsoluteSize.X
		if absW <= 0 then
			return
		end
		local fraction: any = math.clamp((pointerX - absX) / absW, 0, 1)
		local nextValue: any = snap(minValue + fraction * (maxValue - minValue))
		if math.abs(nextValue - value) < step * 0.25 then
			return
		end
		value = nextValue
		paint()
		if opts.onChanged then
			opts.onChanged(value)
		end
	end

	track(ctx, hit.InputBegan, function(inputObject: any)
		if inputObject.UserInputType == Enum.UserInputType.MouseButton1 or inputObject.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			setFromPointer(inputObject.Position.X)
		end
	end)
	track(ctx, hit.InputEnded, function(inputObject: any)
		if inputObject.UserInputType == Enum.UserInputType.MouseButton1 or inputObject.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	track(ctx, UserInputService.InputChanged, function(inputObject: any)
		if dragging and (inputObject.UserInputType == Enum.UserInputType.MouseMovement or inputObject.UserInputType == Enum.UserInputType.Touch) then
			setFromPointer(inputObject.Position.X)
		end
	end)
	track(ctx, UserInputService.InputEnded, function(inputObject: any)
		if inputObject.UserInputType == Enum.UserInputType.MouseButton1 or inputObject.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	track(ctx, hit.MouseEnter, function()
		knob.BackgroundColor3 = PAL.White
	end)

	local setValue: any

	setValue = function(nextValue: any)
		local snapped: any = snap(tonumber(nextValue) or minValue)
		if math.abs(snapped - value) < step * 0.25 then
			return
		end
		value = snapped
		paint()
	end
	addRefresher(ctx, function()
		if opts.get then
			setValue(opts.get())
		end
	end)

	return {
		root = root,
		set = setValue,
		get = function(): number
			return value
		end,
	}
end

local makeChoiceChip: any

makeChoiceChip = function(ctx: any, parent: Instance, x: number, y: number, w: number, h: number, text: string, getActive: any, onClick: any, fontSize: number?): any
	local hover: any = false
	local button: any = makeButton({
		Parent = parent,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = PAL.Raised,
		BackgroundTransparency = 0,
		Font = FONT_BOLD,
		Text = text,
		TextColor3 = PAL.Muted,
		TextSize = fontSize or 9,
		ZIndex = 5,
	})
	rounded(button, 5)
	local buttonStroke: any = stroke(button, PAL.Stroke, 1)
	attachPress(ctx, button)

	local paint: any

	paint = function()
		local active: any = getActive() == true
		if active then
			button.BackgroundColor3 = PAL.AccentTint
			buttonStroke.Color = PAL.AccentDeep
			button.TextColor3 = PAL.AccentSoft
		elseif hover then
			button.BackgroundColor3 = PAL.RaisedHover
			buttonStroke.Color = PAL.AccentSoft
			button.TextColor3 = PAL.Text
		else
			button.BackgroundColor3 = PAL.Raised
			buttonStroke.Color = PAL.Stroke
			button.TextColor3 = PAL.Muted
		end
	end
	paint()
	track(ctx, button.MouseEnter, function()
		hover = true
		paint()
	end)
	track(ctx, button.MouseLeave, function()
		hover = false
		paint()
	end)
	track(ctx, button.Activated, function()
		if onClick then
			onClick()
		end
		paint()
	end)
	addRefresher(ctx, paint)
	return { button = button, refresh = paint }
end

local makeActionButton: any

makeActionButton = function(ctx: any, parent: Instance, x: number, y: number, w: number, h: number, text: string, styleName: string, onClick: any, opts: any?): any
	opts = opts or {}
	local styles: {[string]: any} = {
		default = { bg = PAL.Raised, border = PAL.Stroke, text = PAL.Text, hoverBg = PAL.RaisedHover, hoverBorder = PAL.Muted, hoverText = PAL.Text },
		accent = { bg = PAL.AccentTint, border = PAL.AccentDeep, text = PAL.AccentSoft, hoverBg = PAL.AccentDeep, hoverBorder = PAL.Accent, hoverText = PAL.Text },
		primary = { bg = PAL.Accent, border = PAL.AccentHover, text = PAL.Text, hoverBg = PAL.AccentHover, hoverBorder = PAL.Text, hoverText = PAL.Text },
		danger = { bg = PAL.AccentTint, border = PAL.AccentDeep, text = PAL.AccentSoft, hoverBg = PAL.AccentDeep, hoverBorder = PAL.Accent, hoverText = PAL.Text },
		ghost = { bg = PAL.SurfaceHi, border = PAL.Stroke, text = PAL.Muted, hoverBg = PAL.RaisedHover, hoverBorder = PAL.Muted, hoverText = PAL.Text },
	}
	local style: any = styles[styleName] or styles.default
	local hover: any = false
	local button: any = makeButton({
		Parent = parent,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = style.bg,
		BackgroundTransparency = 0,
		Font = opts.font or FONT_BOLD,
		Text = "",
		TextColor3 = style.text,
		TextSize = opts.fontSize or 10,
		ZIndex = 5,
	})
	rounded(button, opts.radius or 6)
	local buttonStroke: any = stroke(button, style.border, 1)
	local label: any = makeLabel({
		Parent = button,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		Font = opts.font or FONT_BOLD,
		Text = text,
		TextColor3 = style.text,
		TextSize = opts.fontSize or 10,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 7,
	})
	attachPress(ctx, button)

	local paint: any

	paint = function(animate: boolean)
		local bg: any = hover and style.hoverBg or style.bg
		local border: any = hover and style.hoverBorder or style.border
		local txt: any = hover and style.hoverText or style.text
		if animate then
			TweenService:Create(button, TWEEN_FAST, { BackgroundColor3 = bg }):Play()
			TweenService:Create(buttonStroke, TWEEN_FAST, { Color = border }):Play()
			label.TextColor3 = txt
		else
			button.BackgroundColor3 = bg
			buttonStroke.Color = border
			label.TextColor3 = txt
		end
	end
	paint(false)
	track(ctx, button.MouseEnter, function()
		hover = true
		paint(true)
	end)
	track(ctx, button.MouseLeave, function()
		hover = false
		paint(true)
	end)
	track(ctx, button.Activated, function()
		if onClick then
			onClick()
		end
	end)
	return {
		button = button,
		label = label,
		setText = function(newText: string)
			label.Text = newText
		end,
	}
end

local makeKeybindButton: any

makeKeybindButton = function(ctx: any, parent: Instance, x: number, y: number, w: number, h: number, opts: any): any
	opts = opts or {}
	local fontSize: any = opts.fontSize or 16
	local hover: any = false
	local button: any = makeButton({
		Parent = parent,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = PAL.Raised,
		BackgroundTransparency = 0,
		ZIndex = 5,
		Text = "",
	})
	rounded(button, 6)
	local buttonStroke: any = stroke(button, PAL.Stroke, 1)
	new("Frame", {
		Name = "Gloss",
		Active = false,
		BackgroundColor3 = PAL.White,
		BackgroundTransparency = 0.82,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 1, 0, 0),
		Size = UDim2.new(1, -2, 0, 1),
		ZIndex = 6,
	}, button)
	new("Frame", {
		Name = "Lip",
		Active = false,
		AnchorPoint = Vector2.new(0, 1),
		BackgroundColor3 = PAL.BaseDeep,
		BackgroundTransparency = 0.4,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 1, 1, -4),
		Size = UDim2.new(1, -2, 0, 3),
		ZIndex = 6,
	}, button)
	local label: any = makeLabel({
		Parent = button,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		Font = FONT_HEAD,
		Text = "...",
		TextColor3 = PAL.Text,
		TextSize = fontSize,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 7,
	})
	attachPress(ctx, button)

	local refresh: any

	refresh = function()
		local state: any = "idle"
		if opts.getState then
			state = opts.getState()
		end
		local capturing: any = state == "capturing"
		local active: any = state == "active" or state == "on"
		local text: any = opts.getText and opts.getText() or "--"
		if capturing then
			button.BackgroundColor3 = PAL.SurfaceHi
			buttonStroke.Color = PAL.Accent
			label.TextColor3 = PAL.AccentSoft
			label.Text = "..."
		elseif active then
			button.BackgroundColor3 = PAL.AccentTint
			buttonStroke.Color = PAL.AccentDeep
			label.TextColor3 = PAL.AccentSoft
			label.Text = text
		elseif hover then
			button.BackgroundColor3 = PAL.RaisedHover
			buttonStroke.Color = PAL.AccentSoft
			label.TextColor3 = PAL.Text
			label.Text = text
		else
			button.BackgroundColor3 = PAL.Raised
			buttonStroke.Color = PAL.Stroke
			label.TextColor3 = PAL.Text
			label.Text = text
		end
	end
	refresh()
	track(ctx, button.MouseEnter, function()
		hover = true
		refresh()
	end)
	track(ctx, button.MouseLeave, function()
		hover = false
		refresh()
	end)
	track(ctx, button.Activated, function()
		if opts.onClick then
			opts.onClick()
		end
		refresh()
	end)
	addRefresher(ctx, refresh)
	return { button = button, label = label, refresh = refresh }
end

local notify: any

notify = function(ctx: any, message: string, color: Color3?)
	if not ctx.toastLabel or ctx.destroyed then
		return
	end
	ctx.toastLabel.Text = message
	ctx.toastLabel.TextColor3 = color or PAL.AccentSoft
	ctx.toastLabel.Visible = true
	ctx.toastExpires = os.clock() + 2.4
end

local finishCapture: any

finishCapture = function(ctx: any)
	if ctx.captureTarget ~= nil then
		ctx.captureTarget = nil
		ctx.captureLockUntil = os.clock() + 0.35
	end
end

local cancelCapture: any

cancelCapture = function(ctx: any)
	finishCapture(ctx)
end

local toggleCapture: any

toggleCapture = function(ctx: any, target: string)
	if ctx.captureTarget == target then
		finishCapture(ctx)
		notify(ctx, "Key capture cancelled.", PAL.Muted)
	else
		ctx.captureTarget = target
		notify(ctx, "Press a key for " .. targetName(target) .. ". Escape cancels.", PAL.AccentSoft)
	end
	if ctx.refreshAll then
		ctx.refreshAll()
	end
end

local validateCapture: any

validateCapture = function(ctx: any, target: string, key: any): (boolean, string?)
	if key == nil or key == Enum.KeyCode.Unknown or RESERVED_KEYS[key] then
		return false, "That key is reserved."
	end
	for otherTarget, bound in pairs(ctx.config.Keys) do
		if otherTarget ~= target and type(bound) == "string" and bound == key.Name then
			return false, "Already bound to " .. targetName(otherTarget) .. "."
		end
	end
	return true, nil
end

local handleCaptureInput: any

handleCaptureInput = function(ctx: any, inputObject: any): boolean
	local target: any = ctx.captureTarget
	if target == nil then
		return false
	end
	if inputObject.UserInputType ~= Enum.UserInputType.Keyboard then
		return true
	end
	if UserInputService:GetFocusedTextBox() then
		return true
	end
	local key: any = inputObject.KeyCode
	if key == nil then
		return true
	end
	finishCapture(ctx)
	if key == Enum.KeyCode.Escape then
		notify(ctx, "Key capture cancelled.", PAL.Muted)
		if ctx.refreshAll then
			ctx.refreshAll()
		end
		return true
	end
	local ok, message = validateCapture(ctx, target, key)
	if not ok then
		notify(ctx, message or "That key is not allowed.", PAL.Ember)
		if ctx.refreshAll then
			ctx.refreshAll()
		end
		return true
	end
	ctx.config.Keys[target] = key.Name
	notify(ctx, targetName(target) .. " bound to " .. keyLabel(key.Name) .. ".", PAL.Success)
	if ctx.refreshAll then
		ctx.refreshAll()
	end
	return true
end

local pageHeader: any

pageHeader = function(ctx: any, page: Instance, index: string, title: string, subtitle: string, iconId: string?)
	local badge: any = new("Frame", {
		Name = "HeaderBadge",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(22, 14),
		Size = UDim2.fromOffset(38, 38),
		ZIndex = 4,
	}, page)
	rounded(badge, 9)
	stroke(badge, PAL.AccentDeep, 1, 0.15)
	paintGradient(badge, Color3.fromRGB(74, 22, 32), PAL.BaseDeep, 90)
	local badgeGlow: any = new("Frame", {
		Name = "BadgeGlow",
		Active = false,
		BackgroundColor3 = PAL.Accent,
		BackgroundTransparency = 0.86,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(19, 19),
		Size = UDim2.fromOffset(34, 34),
		ZIndex = 5,
	}, badge)
	rounded(badgeGlow, 17)
	local icon: any = makeVectorIcon(badge, 24, iconId or "home", 6, PAL.AccentSoft)
	icon.root.Position = UDim2.fromOffset(7, 7)
	makeLabel({
		Parent = page,
		Position = UDim2.fromOffset(70, 8),
		Size = UDim2.fromOffset(400, 12),
		Font = FONT_BOLD,
		Text = index .. "  " .. subtitle,
		TextColor3 = PAL.AccentSoft,
		TextSize = 9,
		ZIndex = 5,
	})
	makeLabel({
		Parent = page,
		Position = UDim2.fromOffset(70, 17),
		Size = UDim2.fromOffset(380, 42),
		Font = FONT_HEAD,
		Text = title,
		TextColor3 = PAL.Text,
		TextSize = 32,
		ZIndex = 5,
	})
	local rule: any = new("Frame", {
		Name = "Rule",
		Active = false,
		BackgroundColor3 = PAL.Edge,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(22, 68),
		Size = UDim2.fromOffset(644, 1),
		ZIndex = 4,
	}, page)
	new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, rule)
end

local makePage: any

makePage = function(ctx: any, id: string): any
	local page: any = new("Frame", {
		Name = "Page_" .. id,
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(688, 548),
		Visible = false,
		ZIndex = 3,
	}, ctx.content)
	ctx.pages[id] = page
	return page
end
local readBrainStats: any
readBrainStats = function(ctx: any): any
	if ctx.api and ctx.api.brain and type(ctx.api.brain.getStats) == "function" then
		local ok, res = pcall(ctx.api.brain.getStats)
		if ok and type(res) == "table" then
			return res
		end
	end
	return {}
end

local makeStatRow: any

makeStatRow = function(parent: Instance, y: number, text: string, valueX: number, valueW: number, valueSize: number?, captionX: number?, captionW: number?): any
	makeLabel({
		Parent = parent,
		Position = UDim2.fromOffset(captionX or 16, y + 4),
		Size = UDim2.fromOffset(captionW or 130, 12),
		Font = FONT_BOLD,
		Text = text,
		TextColor3 = PAL.Dim,
		TextSize = 8,
		ZIndex = 6,
	})
	return makeLabel({
		Parent = parent,
		Position = UDim2.fromOffset(valueX, y),
		Size = UDim2.fromOffset(valueW, 18),
		Font = FONT_HEAD,
		Text = "--",
		TextColor3 = PAL.Text,
		TextSize = valueSize or 13,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 6,
	})
end

local executorGlobal: any

executorGlobal = function(name: string): any
	local globalTable: any = _G
	local direct: any = globalTable[name]
	if direct ~= nil then
		return direct
	end
	local sharedTable: any = shared
	local sharedValue: any = sharedTable[name]
	if sharedValue ~= nil then
		return sharedValue
	end
	local getgenvRaw: any = rawget(_G, "getgenv")
	if type(getgenvRaw) == "function" then
		local ok, env = pcall(getgenvRaw)
		if ok and type(env) == "table" then
			local envTable: any = env
			if envTable[name] ~= nil then
				return envTable[name]
			end
		end
	end
	return nil
end

local encodeQueryValue: any

encodeQueryValue = function(text: any): string
	local ok, encoded = pcall(function()
		return HttpService:UrlEncode(tostring(text))
	end)
	if ok and type(encoded) == "string" then
		return encoded
	end
	return tostring(text)
end

local httpGetText: any

httpGetText = function(url: string): string?
	local requestFn: any = executorGlobal("request")
	if type(requestFn) == "function" then
		local ok, response = pcall(requestFn, { Url = url, Method = "GET" })
		if ok and type(response) == "table" then
			local data: any = response
			local body: any = data.Body or data.body
			if type(body) == "string" and #body > 0 then
				return body
			end
		end
	end
	local httpRequestFn: any = executorGlobal("http_request")
	if type(httpRequestFn) == "function" then
		local ok, response = pcall(httpRequestFn, { Url = url, Method = "GET" })
		if ok and type(response) == "table" then
			local data: any = response
			local body: any = data.Body or data.body
			if type(body) == "string" and #body > 0 then
				return body
			end
		end
	end
	local okGame, bodyGame = pcall(function()
		local gameAny: any = game
		return gameAny:HttpGet(url)
	end)
	if okGame and type(bodyGame) == "string" and #bodyGame > 0 then
		return bodyGame
	end
	return nil
end

local decodeJsonText: any

decodeJsonText = function(text: string?): any
	if type(text) ~= "string" or #text == 0 then
		return nil
	end
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(text)
	end)
	if ok then
		return decoded
	end
	return nil
end

local serverListFromText: any

serverListFromText = function(decoded: any): any
	if type(decoded) ~= "table" then
		return nil
	end
	local data: any = decoded
	if type(data.servers) == "table" then
		return data.servers
	end
	if type(data.data) == "table" then
		local inner: any = data.data
		if type(inner.servers) == "table" then
			return inner.servers
		end
		if #inner > 0 then
			return inner
		end
	end
	if #data > 0 then
		return data
	end
	return nil
end

local regionFromServerEntry: any

regionFromServerEntry = function(entry: any): (string?, string?)
	if type(entry) ~= "table" then
		return nil, nil
	end
	local data: any = entry
	local city: any = data.city
	local countryCode: any = data.region_code or data.country_code
	if (type(city) ~= "string" or #city == 0) and type(data.server) == "table" then
		local inner: any = data.server
		if type(city) ~= "string" or #city == 0 then
			city = inner.city
		end
		countryCode = countryCode or inner.region_code or inner.country_code
	end
	if type(city) == "string" and #city > 0 then
		if type(countryCode) == "string" and #countryCode == 2 then
			return city, string.upper(countryCode)
		end
		return city, nil
	end
	return nil, nil
end

local jobIdFromEntry: any

jobIdFromEntry = function(entry: any): string?
	if type(entry) == "string" then
		if #entry > 8 then
			return entry
		end
		return nil
	end
	if type(entry) ~= "table" then
		return nil
	end
	local data: any = entry
	for _, key in ipairs({"id", "job_id", "jobId", "server_id", "serverId", "guid"}) do
		local value: any = data[key]
		if type(value) == "string" and #value > 8 then
			return value
		end
	end
	if type(data.server) == "table" then
		return jobIdFromEntry(data.server)
	end
	return nil
end

local findHopCandidate: any

findHopCandidate = function(): (string?, string?)
	local placeId: any = tostring(game.PlaceId)
	local currentJob: any = game.JobId
	if type(currentJob) ~= "string" or #currentJob == 0 then
		return nil, "No live server"
	end
	local detailsUrl: any = "https://apis.rovalra.com/v1/servers/details?place_id=" .. placeId .. "&server_ids=" .. encodeQueryValue(currentJob)
	local details: any = decodeJsonText(httpGetText(detailsUrl))
	local detailsList: any = serverListFromText(details)
	local city: string? = nil
	local countryCode: string? = nil
	if type(detailsList) == "table" then
		local list: any = detailsList
		for _, entry in ipairs(list) do
			local foundCity, foundCountryCode = regionFromServerEntry(entry)
			if foundCity ~= nil then
				city = foundCity
				countryCode = foundCountryCode
				break
			end
		end
	end
	local candidates: {string} = {}
	local seen: {[string]: boolean} = {[currentJob] = true}
	if city ~= nil and #city > 0 then
		local regionUrl: any = "https://apis.rovalra.com/v1/servers/region?place_id=" .. placeId .. "&limit=100&city=" .. encodeQueryValue(city)
		if countryCode ~= nil and #countryCode == 2 then
			regionUrl = regionUrl .. "&country=" .. encodeQueryValue(countryCode)
		end
		regionUrl = regionUrl .. "&cursor=0"
		local regionList: any = serverListFromText(decodeJsonText(httpGetText(regionUrl)))
		if type(regionList) == "table" then
			local list: any = regionList
			for _, entry in ipairs(list) do
				local id: any = jobIdFromEntry(entry)
				if id ~= nil and not seen[id] then
					seen[id] = true
					table.insert(candidates, id)
				end
			end
		end
	end
	if #candidates > 0 then
		return candidates[math.random(1, #candidates)], city
	end
	local publicUrl: any = "https://games.roblox.com/v1/games/" .. placeId .. "/servers/Public?limit=100&sortOrder=Asc&excludeFullGames=true"
	local publicList: any = serverListFromText(decodeJsonText(httpGetText(publicUrl)))
	if type(publicList) == "table" then
		local list: any = publicList
		for _, entry in ipairs(list) do
			local id: any = jobIdFromEntry(entry)
			if id ~= nil and not seen[id] then
				seen[id] = true
				table.insert(candidates, id)
			end
		end
	end
	if #candidates == 0 then
		return nil, "No servers found"
	end
	return candidates[math.random(1, #candidates)], city and ("region " .. city) or "public"
end

local rejoinCurrentServer: any

rejoinCurrentServer = function(): (boolean, string)
	local jobId: any = game.JobId
	if type(jobId) ~= "string" or #jobId == 0 then
		return false, "No live server"
	end
	local ok: any = pcall(function()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, jobId, LocalPlayer)
	end)
	if not ok then
		return false, "Rejoin failed"
	end
	return true, "Rejoining current server"
end

local hopToFreshServer: any

hopToFreshServer = function(): (boolean, string)
	local okFind, candidate, info = pcall(findHopCandidate)
	if not okFind then
		return false, "Region lookup failed"
	end
	if type(candidate) ~= "string" or #candidate == 0 then
		return false, tostring(info or "No servers found")
	end
	local regionText: any = type(info) == "string" and info or "public"
	local okTeleport: any = pcall(function()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, candidate, LocalPlayer)
	end)
	if not okTeleport then
		return false, "Hop failed"
	end
	return true, "Hopping to " .. regionText
end

local buildHome: any

buildHome = function(ctx: any, page: any)
	local config: any = ctx.config
	pageHeader(ctx, page, "01", "HOME", "OVERVIEW", "home")

	makeLabel({
		Parent = page,
		Position = UDim2.fromOffset(478, 13),
		Size = UDim2.fromOffset(186, 11),
		Font = FONT_BOLD,
		Text = "IN SERVER",
		TextColor3 = PAL.Dim,
		TextSize = 8,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 5,
	})
	local playerCountLabel: any = makeLabel({
		Parent = page,
		Position = UDim2.fromOffset(478, 25),
		Size = UDim2.fromOffset(186, 30),
		Font = FONT_HEAD,
		RichText = true,
		Text = "0 / 15",
		TextColor3 = PAL.Text,
		TextSize = 26,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 5,
	})

	local banner: any = makePanel(ctx, page, 24, 82, 640, 150, { tinted = true, radius = 9 })
	addRail(banner, 150)

	local eyebrow: any = new("Frame", {
		Name = "Eyebrow",
		Active = false,
		BackgroundColor3 = PAL.AccentTint,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(20, 14),
		Size = UDim2.fromOffset(128, 18),
		ZIndex = 4,
	}, banner)
	rounded(eyebrow, 4)
	stroke(eyebrow, PAL.AccentDeep, 1)
	makeLabel({
		Parent = eyebrow,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		Font = FONT_BOLD,
		Text = "AUTO FIGHT",
		TextColor3 = PAL.AccentSoft,
		TextSize = 8,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 5,
	})
	makeLabel({
		Parent = banner,
		Position = UDim2.fromOffset(158, 17),
		Size = UDim2.fromOffset(120, 11),
		Font = FONT_BOLD,
		Text = "TSB NATIVE",
		TextColor3 = PAL.Dim,
		TextSize = 8,
		ZIndex = 4,
	})
	addDivider(banner, 436, 14, 1).Size = UDim2.fromOffset(1, 120)

	makeLabel({
		Parent = banner,
		Position = UDim2.fromOffset(452, 16),
		Size = UDim2.fromOffset(168, 11),
		Font = FONT_BOLD,
		Text = "PROFILE",
		TextColor3 = PAL.Dim,
		TextSize = 8,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 4,
	})
	local metricDefs: any = {
		{ label = "REACTION", get = function(): string
			return string.format("%.2fs", tonumber(config.AutoBlock.ReactionMax) or 0)
		end },
		{ label = "SLOW EXTRA", get = function(): string
			return string.format("%.2fs", tonumber(config.AutoBlock.SlowExtraMax) or 0)
		end },
		{ label = "M1 DELAY", get = function(): string
			return string.format("%.2fs", tonumber(config.AutoBlock.CounterDelayMax) or 0)
		end },
	}
	local metricValues: any = {}
	for metricIndex, metric in ipairs(metricDefs) do
		local metricY: any = 34 + (metricIndex - 1) * 28
		makeLabel({
			Parent = banner,
			Position = UDim2.fromOffset(452, metricY + 3),
			Size = UDim2.fromOffset(90, 12),
			Font = FONT_BOLD,
			Text = metric.label,
			TextColor3 = PAL.Dim,
			TextSize = 8,
			ZIndex = 4,
		})
		metricValues[metricIndex] = makeLabel({
			Parent = banner,
			Position = UDim2.fromOffset(542, metricY - 1),
			Size = UDim2.fromOffset(78, 18),
			Font = FONT_HEAD,
			Text = metric.get(),
			TextColor3 = PAL.AccentSoft,
			TextSize = 15,
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 4,
		})
		if metricIndex < 3 then
			addDivider(banner, 452, metricY + 21, 168)
		end
	end
	addDivider(banner, 452, 111, 168)
	makeLabel({
		Parent = banner,
		Position = UDim2.fromOffset(452, 121),
		Size = UDim2.fromOffset(90, 12),
		Font = FONT_BOLD,
		Text = "PING",
		TextColor3 = PAL.Dim,
		TextSize = 8,
		ZIndex = 4,
	})
	local profilePingLabel: any = makeLabel({
		Parent = banner,
		Position = UDim2.fromOffset(542, 117),
		Size = UDim2.fromOffset(78, 18),
		Font = FONT_HEAD,
		Text = "-- ms",
		TextColor3 = PAL.Dim,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 4,
	})

	makeLabel({
		Parent = banner,
		Position = UDim2.fromOffset(24, 40),
		Size = UDim2.fromOffset(420, 54),
		Font = FONT_HEAD,
		Text = "FIGHTS",
		TextColor3 = PAL.Accent,
		TextSize = 46,
		TextTransparency = 0.58,
		ZIndex = 3,
	})
	local heroTitle: any = makeLabel({
		Parent = banner,
		Position = UDim2.fromOffset(20, 36),
		Size = UDim2.fromOffset(420, 54),
		Font = FONT_HEAD,
		Text = "FIGHTS",
		TextColor3 = PAL.Text,
		TextSize = 46,
		ZIndex = 4,
	})
	new("UIGradient", {
		Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 170, 179)),
		Rotation = 90,
	}, heroTitle)
	local flashRule: any = new("Frame", {
		Name = "FlashRule",
		Active = false,
		BackgroundColor3 = PAL.Accent,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(22, 96),
		Size = UDim2.fromOffset(26, 2),
		ZIndex = 4,
	}, banner)
	rounded(flashRule, 1)
	paintGradient(flashRule, PAL.AccentHover, PAL.AccentDeep, 0)
	makeLabel({
		Parent = banner,
		Position = UDim2.fromOffset(56, 90),
		Size = UDim2.fromOffset(280, 11),
		Font = FONT_BOLD,
		Text = "THE STRONGEST BATTLEGROUNDS",
		TextColor3 = PAL.Muted,
		TextSize = 8,
		ZIndex = 4,
	})
	makeLabel({
		Parent = banner,
		Position = UDim2.fromOffset(22, 108),
		Size = UDim2.fromOffset(340, 13),
		Font = FONT_BODY,
		Text = "Humanized auto block with a self-learning fight brain",
		TextColor3 = PAL.Muted,
		TextSize = 10,
		ZIndex = 4,
	})
	local stateChip: any = new("Frame", {
		Name = "StateChip",
		Active = false,
		BackgroundColor3 = PAL.BaseDeep,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(20, 124),
		Size = UDim2.fromOffset(216, 20),
		ZIndex = 4,
	}, banner)
	rounded(stateChip, 5)
	local stateChipStroke: any = stroke(stateChip, PAL.StrokeSoft, 1)
	local stateDot: any = new("Frame", {
		Name = "Dot",
		Active = false,
		BackgroundColor3 = PAL.Dim,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(9, 7),
		Size = UDim2.fromOffset(6, 6),
		ZIndex = 5,
	}, stateChip)
	rounded(stateDot, 3)
	local stateLabel: any = makeLabel({
		Parent = stateChip,
		Position = UDim2.fromOffset(22, 4),
		Size = UDim2.fromOffset(188, 12),
		Font = FONT_BOLD,
		Text = "AUTO FIGHT : OFF",
		TextColor3 = PAL.Muted,
		TextSize = 9,
		ZIndex = 5,
	})

	local serverCard: any = makePanel(ctx, page, 24, 248, 392, 126, { radius = 8 })
	makeLabel({ Parent = serverCard, Position = UDim2.fromOffset(16, 13), Size = UDim2.fromOffset(20, 16), Font = FONT_HEAD, Text = "01", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = serverCard, Position = UDim2.fromOffset(39, 9), Size = UDim2.fromOffset(200, 22), Font = FONT_HEAD, Text = "SERVER CONTROL", TextColor3 = PAL.Text, TextSize = 17, ZIndex = 5 })
	makeLabel({ Parent = serverCard, Position = UDim2.fromOffset(286, 15), Size = UDim2.fromOffset(90, 11), Font = FONT_BOLD, Text = "SHORTCUTS", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(serverCard, 16, 38, 360)

	local makeCommandRow: any

	makeCommandRow = function(x: number, y: number, w: number, title: string, sub: string, onClick: any): any
		local button: any = makeButton({
			Parent = serverCard,
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(w, 34),
			BackgroundColor3 = PAL.Raised,
			BackgroundTransparency = 0,
			ZIndex = 5,
		})
		rounded(button, 6)
		local buttonStroke: any = stroke(button, PAL.StrokeSoft, 1)
		makeLabel({ Parent = button, Position = UDim2.fromOffset(14, 4), Size = UDim2.fromOffset(260, 13), Font = FONT_BOLD, Text = title, TextColor3 = PAL.Text, TextSize = 10, ZIndex = 6 })
		makeLabel({ Parent = button, Position = UDim2.fromOffset(14, 17), Size = UDim2.fromOffset(260, 12), Font = FONT_BODY, Text = sub, TextColor3 = PAL.Dim, TextSize = 9, ZIndex = 6 })
		local arrow: any = makeLabel({ Parent = button, Position = UDim2.fromOffset(w - 28, 7), Size = UDim2.fromOffset(16, 18), Font = FONT_HEAD, Text = ">", TextColor3 = PAL.Dim, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 })
		attachPress(ctx, button)
		track(ctx, button.MouseEnter, function()
			TweenService:Create(button, TWEEN_FAST, { BackgroundColor3 = PAL.RaisedHover }):Play()
			TweenService:Create(buttonStroke, TWEEN_FAST, { Color = PAL.Stroke }):Play()
			TweenService:Create(arrow, TWEEN_FAST, { TextColor3 = PAL.AccentSoft, Position = UDim2.fromOffset(w - 25, 7) }):Play()
		end)
		track(ctx, button.MouseLeave, function()
			TweenService:Create(button, TWEEN_FAST, { BackgroundColor3 = PAL.Raised }):Play()
			TweenService:Create(buttonStroke, TWEEN_FAST, { Color = PAL.StrokeSoft }):Play()
			TweenService:Create(arrow, TWEEN_FAST, { TextColor3 = PAL.Dim, Position = UDim2.fromOffset(w - 28, 7) }):Play()
		end)
		track(ctx, button.Activated, function()
			if onClick then
				onClick()
			end
		end)
		return button
	end

	local rejoinButton: any = makeCommandRow(16, 46, 360, "REJOIN SERVER", "Reset session state", function()
		local ok, message = rejoinCurrentServer()
		if ok then
			notify(ctx, message, PAL.AccentSoft)
		else
			notify(ctx, message, PAL.Ember)
		end
	end)
	local hopButton: any = makeCommandRow(16, 84, 360, "SERVER HOP", "Move to a fresh server", function()
		notify(ctx, "Finding a fresh server...", PAL.AccentSoft)
		task.spawn(function()
			local ok, message = hopToFreshServer()
			if ok then
				notify(ctx, message, PAL.Success)
			else
				notify(ctx, message, PAL.Ember)
			end
		end)
	end)
	rejoinButton.Name = "RejoinButton"
	hopButton.Name = "HopButton"

	local liveCard: any = makePanel(ctx, page, 432, 248, 232, 126, { radius = 8 })
	local liveRing: any = new("Frame", {
		Name = "LiveRing",
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(13, 50),
		Size = UDim2.fromOffset(13, 13),
		ZIndex = 5,
	}, liveCard)
	rounded(liveRing, 7)
	local liveRingStroke: any = stroke(liveRing, PAL.AccentDeep, 1, 0.45)
	makeLabel({ Parent = liveCard, Position = UDim2.fromOffset(14, 13), Size = UDim2.fromOffset(20, 16), Font = FONT_HEAD, Text = "02", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = liveCard, Position = UDim2.fromOffset(38, 10), Size = UDim2.fromOffset(170, 20), Font = FONT_HEAD, Text = "LIVE STATUS", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	addDivider(liveCard, 14, 38, 204)
	local liveDot: any = new("Frame", {
		Name = "LiveDot",
		Active = false,
		BackgroundColor3 = PAL.Dim,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(16, 53),
		Size = UDim2.fromOffset(7, 7),
		ZIndex = 5,
	}, liveCard)
	rounded(liveDot, 4)
	local liveStatusLabel: any = makeLabel({
		Parent = liveCard,
		Position = UDim2.fromOffset(30, 44),
		Size = UDim2.fromOffset(188, 24),
		Font = FONT_HEAD,
		Text = "Ready",
		TextColor3 = PAL.Text,
		TextSize = 19,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 5,
	})
	makeLabel({ Parent = liveCard, Position = UDim2.fromOffset(16, 78), Size = UDim2.fromOffset(120, 11), Font = FONT_BOLD, Text = "CHAIN", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })
	local liveEcho: any = makeLabel({
		Parent = liveCard,
		Position = UDim2.fromOffset(16, 92),
		Size = UDim2.fromOffset(200, 12),
		Font = FONT_BOLD,
		Text = "chain idle",
		TextColor3 = PAL.Muted,
		TextSize = 9,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 5,
	})
	ctx.homeLiveRing = liveRing

	local creditsCard: any = makePanel(ctx, page, 24, 386, 640, 146, { radius = 8 })
	makeLabel({ Parent = creditsCard, Position = UDim2.fromOffset(16, 12), Size = UDim2.fromOffset(20, 16), Font = FONT_HEAD, Text = "03", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = creditsCard, Position = UDim2.fromOffset(38, 9), Size = UDim2.fromOffset(180, 22), Font = FONT_HEAD, Text = "CREDITS", TextColor3 = PAL.Text, TextSize = 17, ZIndex = 5 })
	makeLabel({ Parent = creditsCard, Position = UDim2.fromOffset(400, 15), Size = UDim2.fromOffset(224, 12), Font = FONT_BOLD, Text = "CONTRIBUTORS", TextColor3 = PAL.Dim, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(creditsCard, 16, 36, 608)

	local credits: any = {
		{ role = "OWNER", name = "@amysteryman765", sub = "Creator", initial = "A", tint = Color3.fromRGB(255, 70, 86) },
		{ role = "HELPER", name = "DeepSeek V4.1", sub = "Script helper", initial = "D", tint = Color3.fromRGB(108, 132, 244) },
		{ role = "TESTER", name = "@drunkborne", sub = "Testing", initial = "T", tint = Color3.fromRGB(224, 158, 82) },
		{ role = "MIT", name = "Ayer @aristooey", sub = "Auto Block: Original work by Ayer (@aristooey)", initial = "M", tint = Color3.fromRGB(70, 184, 154) },
	}
	for creditIndex, info in ipairs(credits) do
		local column: any = (creditIndex - 1) % 2
		local row: any = math.floor((creditIndex - 1) / 2)
		local x: any = 16 + column * 308
		local y: any = 44 + row * 46
		local avatar: any = new("Frame", {
			Name = "Avatar",
			Active = false,
			BackgroundColor3 = PAL.SurfaceHi,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(38, 38),
			ZIndex = 5,
		}, creditsCard)
		rounded(avatar, 19)
		stroke(avatar, info.tint, 1.5)
		makeLabel({
			Parent = avatar,
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromScale(1, 1),
			Font = FONT_HEAD,
			Text = info.initial,
			TextColor3 = PAL.Text,
			TextSize = 17,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			ZIndex = 6,
		})
		makeLabel({ Parent = creditsCard, Position = UDim2.fromOffset(x + 46, y - 3), Size = UDim2.fromOffset(200, 11), Font = FONT_BOLD, Text = info.role, TextColor3 = PAL.AccentSoft, TextSize = 9, ZIndex = 5 })
		makeLabel({ Parent = creditsCard, Position = UDim2.fromOffset(x + 46, y + 9), Size = UDim2.fromOffset(240, 17), Font = FONT_BOLD, Text = info.name, TextColor3 = PAL.Text, TextSize = 13, ZIndex = 5 })
		makeLabel({ Parent = creditsCard, Position = UDim2.fromOffset(x + 46, y + 27), Size = UDim2.fromOffset(236, 12), Font = FONT_BODY, Text = info.sub, TextColor3 = PAL.Dim, TextSize = 9, ZIndex = 5 })
	end

	addRefresher(ctx, function()
		local fightOn: any = config.Fights.Enabled == true
		local blockOn: any = config.AutoBlock.Enabled == true
		local trainingOn: any = config.Brain.Training == true
		local brain: any = readBrainStats(ctx)

		local playerCount: any = 0
		local okPlayers, list = pcall(function()
			return Players:GetPlayers()
		end)
		if okPlayers and type(list) == "table" then
			playerCount = #list
		end
		local maxPlayers: any = Players.MaxPlayers
		if not maxPlayers or maxPlayers <= 0 then
			maxPlayers = 15
		end
		playerCountLabel.Text = string.format("<font color=\"rgb(242,239,235)\">%d</font><font color=\"rgb(118,122,138)\"> / %d</font>", playerCount, maxPlayers)

		for metricIndex, metric in ipairs(metricDefs) do
			metricValues[metricIndex].Text = metric.get()
		end
		local ms: any = pingMilliseconds()
		profilePingLabel.Text = pingText(ms)
		profilePingLabel.TextColor3 = pingColor(ms)

		stateLabel.Text = fightOn and "AUTO FIGHT : ON" or "AUTO FIGHT : OFF"
		stateLabel.TextColor3 = fightOn and PAL.Text or PAL.Muted
		stateDot.BackgroundColor3 = fightOn and PAL.Accent or PAL.Dim
		stateChipStroke.Color = fightOn and Color3.fromRGB(120, 34, 46) or PAL.StrokeSoft

		local targetMode: any = config.Fights.TargetMode == "Target" and "Target" or "Auto"
		local statusText: any = "Ready"
		local statusColor: any = PAL.Text
		if fightOn then
			if trainingOn then
				statusText = "Training"
				statusColor = PAL.Success
			elseif targetMode == "Target" then
				statusText = "Locked On"
				statusColor = PAL.AccentSoft
			else
				statusText = "Fighting"
				statusColor = PAL.AccentSoft
			end
		elseif blockOn then
			statusText = "Block Only"
			statusColor = PAL.Ember
		end
		liveStatusLabel.Text = statusText
		liveStatusLabel.TextColor3 = statusColor
		liveDot.BackgroundColor3 = statusColor
		liveRingStroke.Color = fightOn and PAL.AccentDeep or PAL.StrokeSoft
		liveRingStroke.Transparency = fightOn and 0.25 or 0.85

		local targetNameText: any = tostring(brain.target or "none")
		local planText: any = tostring(brain.activePlan or "none")
		if fightOn then
			if targetNameText ~= "none" and targetNameText ~= "" then
				if planText ~= "none" and planText ~= "" then
					liveEcho.Text = targetNameText .. "  -  " .. planText
				else
					liveEcho.Text = targetNameText
				end
			elseif targetMode == "Target" and tostring(config.Fights.TargetLabel or "") ~= "" then
				liveEcho.Text = "Waiting for " .. tostring(config.Fights.TargetLabel)
			else
				liveEcho.Text = "Scanning for targets"
			end
			liveEcho.TextColor3 = PAL.Muted
		elseif blockOn then
			liveEcho.Text = "Block reactions armed"
			liveEcho.TextColor3 = PAL.Ember
		else
			liveEcho.Text = "chain idle"
			liveEcho.TextColor3 = PAL.Muted
		end
	end)
end

local buildMain: any

buildMain = function(ctx: any, page: any)
	local config: any = ctx.config
	pageHeader(ctx, page, "02", "MAIN", "AUTO FIGHT", "main")

	makeLabel({
		Parent = page,
		Position = UDim2.fromOffset(470, 11),
		Size = UDim2.fromOffset(170, 12),
		Font = FONT_BOLD,
		Text = "MASTER STATUS",
		TextColor3 = PAL.Dim,
		TextSize = 8,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 5,
	})
	local headerState: any = makeLabel({
		Parent = page,
		Position = UDim2.fromOffset(470, 25),
		Size = UDim2.fromOffset(170, 24),
		Font = FONT_HEAD,
		Text = "OFFLINE",
		TextColor3 = PAL.Dim,
		TextSize = 19,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 5,
	})

	local masterCard: any = makePanel(ctx, page, 24, 82, 640, 74, { tinted = true, radius = 9 })
	addRail(masterCard, 74)
	makeIcon(masterCard, 16, 17, 40, "AF", true, 8)
	makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(68, 8), Size = UDim2.fromOffset(220, 26), Font = FONT_HEAD, Text = "AUTO FIGHT", TextColor3 = PAL.Text, TextSize = 20, ZIndex = 5 })
	makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(68, 34), Size = UDim2.fromOffset(320, 14), Font = FONT_BODY, Text = "Runs the fight brain and humanized auto block together.", TextColor3 = PAL.Muted, TextSize = 9, ZIndex = 5 })
	makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(386, 31), Size = UDim2.fromOffset(42, 11), Font = FONT_BOLD, Text = "HOTKEY", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })
	local keyBadge: any = new("Frame", { Name = "KeyBadge", Active = false, BackgroundColor3 = PAL.BaseDeep, BorderSizePixel = 0, Position = UDim2.fromOffset(430, 24), Size = UDim2.fromOffset(46, 22), ZIndex = 5 }, masterCard)
	rounded(keyBadge, 4)
	stroke(keyBadge, PAL.StrokeSoft, 1)
	local keyBadgeLabel: any = makeLabel({ Parent = keyBadge, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromScale(1, 1), Font = FONT_HEAD, Text = "E", TextColor3 = PAL.AccentSoft, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 6 })
	local masterState: any = makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(514, 25), Size = UDim2.fromOffset(34, 22), Font = FONT_HEAD, Text = "OFF", TextColor3 = PAL.Muted, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local masterSwitch: any = makeSwitch(ctx, masterCard, 556, 21, {
		on = false,
		onChanged = function(on: boolean)
			if type(ctx.api.setEnabled) == "function" then
				pcall(ctx.api.setEnabled, on)
			end
			if ctx.refreshAll then
				ctx.refreshAll()
			end
		end,
	})

	local openSelector: any
	local closeSelector: any
	local selectTarget: any

	local targetCard: any = makePanel(ctx, page, 24, 164, 640, 180, { radius = 8 })
	makeLabel({ Parent = targetCard, Position = UDim2.fromOffset(16, 9), Size = UDim2.fromOffset(240, 22), Font = FONT_HEAD, Text = "TARGET SELECTOR", TextColor3 = PAL.Text, TextSize = 17, ZIndex = 5 })
	makeLabel({ Parent = targetCard, Position = UDim2.fromOffset(440, 15), Size = UDim2.fromOffset(184, 11), Font = FONT_BOLD, Text = "AUTO OR LOCKED", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(targetCard, 16, 36, 608)

	makeLabel({ Parent = targetCard, Position = UDim2.fromOffset(16, 45), Size = UDim2.fromOffset(140, 11), Font = FONT_BOLD, Text = "CURRENT TARGET", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })
	local modeChip: any = new("Frame", {
		Name = "ModeChip",
		Active = false,
		BackgroundColor3 = PAL.AccentTint,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(500, 45),
		Size = UDim2.fromOffset(124, 22),
		ZIndex = 5,
	}, targetCard)
	rounded(modeChip, 5)
	local modeChipStroke: any = stroke(modeChip, PAL.AccentDeep, 1)
	local modeChipLabel: any = makeLabel({ Parent = modeChip, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromScale(1, 1), Font = FONT_BOLD, Text = "AUTO", TextColor3 = PAL.AccentSoft, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 6 })
	local currentTargetLabel: any = makeLabel({ Parent = targetCard, Position = UDim2.fromOffset(16, 58), Size = UDim2.fromOffset(470, 26), Font = FONT_HEAD, Text = "Nearest Enemy", TextColor3 = PAL.Text, TextSize = 19, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 })
	local currentTargetSub: any = makeLabel({ Parent = targetCard, Position = UDim2.fromOffset(16, 86), Size = UDim2.fromOffset(608, 13), Font = FONT_BODY, Text = "", TextColor3 = PAL.Muted, TextSize = 9, ZIndex = 5 })
	makeLabel({ Parent = targetCard, Position = UDim2.fromOffset(16, 108), Size = UDim2.fromOffset(300, 11), Font = FONT_BOLD, Text = "SELECT A TARGET", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })

	local selectorButton: any = makeActionButton(ctx, targetCard, 16, 124, 300, 42, "TARGET SELECTOR", "accent", function()
		openSelector()
	end, { fontSize = 11 })
	local autoButton: any = makeActionButton(ctx, targetCard, 328, 124, 296, 42, "AUTO", "default", function()
		if type(ctx.api.setTargetMode) == "function" then
			pcall(ctx.api.setTargetMode, "Auto")
		end
		closeSelector()
		if ctx.refreshAll then
			ctx.refreshAll()
		end
	end, { fontSize = 11 })

	local statusCard: any = makePanel(ctx, page, 24, 358, 640, 92, { radius = 8 })
	makeLabel({ Parent = statusCard, Position = UDim2.fromOffset(16, 9), Size = UDim2.fromOffset(180, 20), Font = FONT_HEAD, Text = "TARGET STATUS", TextColor3 = PAL.Text, TextSize = 15, ZIndex = 5 })
	makeLabel({ Parent = statusCard, Position = UDim2.fromOffset(480, 14), Size = UDim2.fromOffset(144, 11), Font = FONT_BOLD, Text = "READ ONLY", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(statusCard, 16, 34, 608)
	local statusModeValue: any = makeStatRow(statusCard, 44, "MODE", 104, 140, 11, 16, 80)
	local statusEnemiesValue: any = makeStatRow(statusCard, 66, "ENEMIES", 104, 140, 11, 16, 80)
	local statusTargetValue: any = makeStatRow(statusCard, 44, "TARGET", 370, 254, 11, 264, 96)
	local statusPlanValue: any = makeStatRow(statusCard, 66, "ACTIVE PLAN", 370, 254, 11, 264, 96)

	makeLabel({
		Parent = page,
		Position = UDim2.fromOffset(24, 462),
		Size = UDim2.fromOffset(640, 40),
		Font = FONT_BODY,
		Text = "AUTO picks the nearest enemy and keeps fighting it until it is down. TARGET SELECTOR locks one player or the dummy and ignores everyone else. Auto and Target cannot be active together.",
		TextColor3 = PAL.Dim,
		TextSize = 9,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 5,
	})

	local awakeCard: any = makePanel(ctx, page, 24, 506, 640, 38, { radius = 8 })
	makeLabel({ Parent = awakeCard, Position = UDim2.fromOffset(16, 11), Size = UDim2.fromOffset(150, 18), Font = FONT_HEAD, Text = "AWAKENING", TextColor3 = PAL.Text, TextSize = 13, ZIndex = 5 })
	local awakeSwitch: any = makeSwitch(ctx, awakeCard, 176, 3, {
		on = false,
		onChanged = function(on: boolean)
			if type(ctx.api.setUltimate) == "function" then
				pcall(ctx.api.setUltimate, on)
			end
			if ctx.refreshAll then
				ctx.refreshAll()
			end
		end,
	})
	local awakeModes: any = {
		{ mode = "Auto", label = "AUTO", x = 342, w = 74 },
		{ mode = "Recover", label = "RECOVER", x = 420, w = 92 },
		{ mode = "Counter", label = "COUNTER", x = 516, w = 92 },
	}
	for _, item in ipairs(awakeModes) do
		makeChoiceChip(ctx, awakeCard, item.x, 8, item.w, 22, item.label, function(): boolean
			return (config.Fights.UltimateMode or "Auto") == item.mode
		end, function()
			if type(ctx.api.setUltimate) == "function" then
				pcall(ctx.api.setUltimate, nil, item.mode)
			end
			if ctx.refreshAll then
				ctx.refreshAll()
			end
		end, 8)
	end
	addRefresher(ctx, function()
		awakeSwitch.set(config.Fights.UseUltimate == true, false)
	end)

	local modal: any = new("Frame", {
		Name = "TargetModal",
		Active = true,
		BackgroundColor3 = PAL.BaseDeep,
		BackgroundTransparency = 0.18,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(688, 548),
		Visible = false,
		ZIndex = 40,
	}, page)
	local modalPanel: any = new("Frame", {
		Name = "Panel",
		Active = false,
		BackgroundColor3 = PAL.Surface,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(64, 48),
		Size = UDim2.fromOffset(560, 452),
		ZIndex = 41,
	}, modal)
	rounded(modalPanel, 10)
	stroke(modalPanel, PAL.Edge, 1)
	paintGradient(modalPanel, Color3.fromRGB(35, 39, 52), Color3.fromRGB(13, 15, 21), 90)
	makeLabel({ Parent = modalPanel, Position = UDim2.fromOffset(20, 12), Size = UDim2.fromOffset(300, 24), Font = FONT_HEAD, Text = "TARGET SELECTOR", TextColor3 = PAL.Text, TextSize = 19, ZIndex = 44 })
	makeLabel({ Parent = modalPanel, Position = UDim2.fromOffset(20, 38), Size = UDim2.fromOffset(320, 11), Font = FONT_BOLD, Text = "PLAYERS IN SERVER + DUMMY", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 44 })
	makeActionButton(ctx, modalPanel, 468, 14, 76, 26, "CLOSE", "ghost", function()
		closeSelector()
	end, { fontSize = 8 })
	addDivider(modalPanel, 16, 66, 528)

	local listFrame: any = new("ScrollingFrame", {
		Name = "TargetList",
		Active = true,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(16, 74),
		Size = UDim2.fromOffset(528, 350),
		CanvasSize = UDim2.fromOffset(0, 0),
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = PAL.AccentDeep,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		ClipsDescendants = true,
		ZIndex = 44,
	}, modalPanel)
	local emptyLabel: any = makeLabel({
		Parent = listFrame,
		Position = UDim2.fromOffset(8, 16),
		Size = UDim2.fromOffset(480, 24),
		Font = FONT_BODY,
		Text = "No other players or dummy found in this server.",
		TextColor3 = PAL.Muted,
		TextSize = 10,
		Visible = false,
		ZIndex = 45,
	})
	makeLabel({ Parent = modalPanel, Position = UDim2.fromOffset(16, 432), Size = UDim2.fromOffset(528, 12), Font = FONT_BOLD, Text = "Selecting a target turns Auto off. AUTO turns the lock off.", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 44 })

	local selectorOpen: any = false
	local rowCache: any = {}

	local paintRow: any

	paintRow = function(row: any, hover: boolean)
		if row.active then
			row.button.BackgroundColor3 = PAL.AccentTint
			row.buttonStroke.Color = PAL.AccentDeep
			row.nameLabel.TextColor3 = PAL.Text
			row.tagLabel.TextColor3 = PAL.AccentSoft
		elseif not row.selectable then
			row.button.BackgroundColor3 = PAL.Surface
			row.buttonStroke.Color = PAL.StrokeSoft
			row.nameLabel.TextColor3 = PAL.Muted
			row.tagLabel.TextColor3 = PAL.Dim
		elseif hover then
			row.button.BackgroundColor3 = PAL.RaisedHover
			row.buttonStroke.Color = PAL.AccentSoft
			row.nameLabel.TextColor3 = PAL.Text
			row.tagLabel.TextColor3 = PAL.AccentSoft
		else
			row.button.BackgroundColor3 = PAL.Raised
			row.buttonStroke.Color = PAL.StrokeSoft
			row.nameLabel.TextColor3 = PAL.Text
			row.tagLabel.TextColor3 = PAL.Muted
		end
	end

	local makeRow: any

	makeRow = function(key: string)
		local button: any = makeButton({
			Parent = listFrame,
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromOffset(512, 48),
			BackgroundColor3 = PAL.Raised,
			BackgroundTransparency = 0,
			ZIndex = 45,
		})
		rounded(button, 6)
		local buttonStroke: any = stroke(button, PAL.StrokeSoft, 1)
		local avatar: any = new("Frame", {
			Name = "Badge",
			Active = false,
			BackgroundColor3 = PAL.White,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(10, 8),
			Size = UDim2.fromOffset(32, 32),
			ZIndex = 46,
		}, button)
		rounded(avatar, 8)
		stroke(avatar, PAL.AccentDeep, 1)
		paintGradient(avatar, Color3.fromRGB(58, 18, 26), PAL.BaseDeep, 90)
		local initialLabel: any = makeLabel({ Parent = avatar, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromScale(1, 1), Font = FONT_HEAD, Text = "?", TextColor3 = PAL.AccentSoft, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 47 })
		local nameLabel: any = makeLabel({ Parent = button, Position = UDim2.fromOffset(52, 7), Size = UDim2.fromOffset(330, 18), Font = FONT_BOLD, Text = "", TextColor3 = PAL.Text, TextSize = 12, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 46 })
		local subLabel: any = makeLabel({ Parent = button, Position = UDim2.fromOffset(52, 26), Size = UDim2.fromOffset(380, 13), Font = FONT_BODY, Text = "", TextColor3 = PAL.Muted, TextSize = 9, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 46 })
		local tagLabel: any = makeLabel({ Parent = button, Position = UDim2.fromOffset(420, 16), Size = UDim2.fromOffset(78, 14), Font = FONT_HEAD, Text = "", TextColor3 = PAL.Muted, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 46 })
		local row: {[string]: any} = {
			key = key,
			button = button,
			buttonStroke = buttonStroke,
			initialLabel = initialLabel,
			nameLabel = nameLabel,
			subLabel = subLabel,
			tagLabel = tagLabel,
			active = false,
			selectable = true,
			hover = false,
			dataKey = "",
			dataLabel = "",
		}
		attachPress(ctx, button)
		track(ctx, button.MouseEnter, function()
			row.hover = true
			paintRow(row, true)
		end)
		track(ctx, button.MouseLeave, function()
			row.hover = false
			paintRow(row, false)
		end)
		track(ctx, button.Activated, function()
			if row.selectable and row.dataKey ~= "" then
				selectTarget(row.dataKey, row.dataLabel)
			end
		end)
		return row
	end

	openSelector = function()
		selectorOpen = true
		modal.Visible = true
		if ctx.refreshAll then
			ctx.refreshAll()
		end
	end
	closeSelector = function()
		selectorOpen = false
		modal.Visible = false
	end
	selectTarget = function(key: string, label: string)
		if type(ctx.api.setTargetMode) == "function" then
			pcall(ctx.api.setTargetMode, "Target", key, label)
		end
		closeSelector()
		if ctx.refreshAll then
			ctx.refreshAll()
		end
	end

	addRefresher(ctx, function()
		local fightOn: any = config.Fights.Enabled == true
		local trainingOn: any = config.Brain.Training == true
		local locked: any = config.Fights.TargetMode == "Target"
		local brain: any = readBrainStats(ctx)

		masterSwitch.set(fightOn, false)
		masterState.Text = fightOn and "ON" or "OFF"
		masterState.TextColor3 = fightOn and PAL.AccentSoft or PAL.Muted
		keyBadgeLabel.Text = keyLabel(config.Keys.Toggle)
		headerState.Text = fightOn and (trainingOn and "TRAINING" or (locked and "LOCKED" or "ARMED")) or "OFFLINE"
		headerState.TextColor3 = fightOn and (trainingOn and PAL.Success or PAL.AccentSoft) or PAL.Dim

		if locked then
			local label: any = tostring(config.Fights.TargetLabel or "")
			if label == "" then
				label = tostring(config.Fights.TargetKey or "Selected Target")
			end
			currentTargetLabel.Text = label
			currentTargetSub.Text = "Locked to one target. Waits if it dies or respawns and ignores everyone else."
			modeChipLabel.Text = "LOCKED"
			modeChipLabel.TextColor3 = PAL.Text
			modeChip.BackgroundColor3 = PAL.AccentDeep
			modeChipStroke.Color = PAL.Accent
			selectorButton.setText("TARGET SELECTOR  [ACTIVE]")
			autoButton.setText("AUTO")
		else
			local liveTarget: any = tostring(brain.target or "none")
			if liveTarget ~= "" and liveTarget ~= "none" then
				currentTargetLabel.Text = liveTarget
			else
				currentTargetLabel.Text = "Nearest Enemy"
			end
			currentTargetSub.Text = "Fights the nearest enemy and sticks to it until it is down."
			modeChipLabel.Text = "AUTO"
			modeChipLabel.TextColor3 = PAL.AccentSoft
			modeChip.BackgroundColor3 = PAL.AccentTint
			modeChipStroke.Color = PAL.AccentDeep
			selectorButton.setText("TARGET SELECTOR")
			autoButton.setText("AUTO  [ACTIVE]")
		end

		statusModeValue.Text = locked and "TARGET" or "AUTO"
		statusModeValue.TextColor3 = locked and PAL.AccentSoft or PAL.Text
		local enemies: any = tonumber(brain.enemies) or 0
		statusEnemiesValue.Text = enemies == 1 and "1 enemy" or string.format("%d enemies", enemies)
		statusEnemiesValue.TextColor3 = enemies > 0 and PAL.Text or PAL.Dim
		local shownTarget: any = tostring(brain.target or "none")
		if shownTarget == "" or shownTarget == "none" then
			if locked and tostring(config.Fights.TargetLabel or "") ~= "" then
				shownTarget = "waiting for " .. tostring(config.Fights.TargetLabel)
			else
				shownTarget = "--"
			end
		end
		statusTargetValue.Text = shownTarget
		statusTargetValue.TextColor3 = shownTarget == "--" and PAL.Dim or PAL.Text
		local planText: any = tostring(brain.activePlan or "none")
		if planText == "" or planText == "none" then
			statusPlanValue.Text = "--"
			statusPlanValue.TextColor3 = PAL.Dim
		else
			statusPlanValue.Text = planText
			statusPlanValue.TextColor3 = PAL.AccentSoft
		end

		modal.Visible = selectorOpen
		if selectorOpen then
			local roster: any = {}
			if ctx.api and ctx.api.world and type(ctx.api.world.roster) == "function" then
				local okRoster, result = pcall(ctx.api.world.roster)
				if okRoster and type(result) == "table" then
					roster = result
				end
			end
			local seenKeys: any = {}
			local selectableCount: any = 0
			local index: any = 0
			for _, entry in ipairs(roster) do
				local entryType: any = type(entry)
				if entryType == "table" then
					local key: any = tostring(entry.key or "")
					if key ~= "" and not seenKeys[key] then
						seenKeys[key] = true
						local row: any = rowCache[key]
						if row == nil then
							row = makeRow(key)
							rowCache[key] = row
						end
						local kind: any = tostring(entry.kind or "player")
						local label: any = tostring(entry.label or "Unknown")
						local selectable: any = kind ~= "self"
						local active: any = locked and tostring(config.Fights.TargetKey or "") == key
						local alive: any = entry.alive == true
						local health: any = tonumber(entry.health) or 0
						local maxHealth: any = tonumber(entry.maxHealth) or 0
						local distance: any = tonumber(entry.distance) or 0
						row.dataKey = key
						row.dataLabel = label
						row.selectable = selectable
						row.active = active
						row.nameLabel.Text = label
						row.initialLabel.Text = string.upper(string.sub(label, 1, 1))
						if row.initialLabel.Text == "" then
							row.initialLabel.Text = "?"
						end
						if not selectable then
							row.subLabel.Text = "Local player - cannot be targeted"
							row.tagLabel.Text = "YOU"
						elseif not alive then
							row.subLabel.Text = "DOWN - waiting for respawn"
							row.tagLabel.Text = active and "TARGET" or (kind == "dummy" and "DUMMY" or "PLAYER")
							selectableCount += 1
						else
							row.subLabel.Text = string.format("%d / %d HP  -  %.0f studs away", roundValue(health), roundValue(maxHealth), distance)
							row.tagLabel.Text = active and "TARGET" or (kind == "dummy" and "DUMMY" or "PLAYER")
							selectableCount += 1
						end
						row.button.Position = UDim2.fromOffset(0, index * 54)
						row.button.LayoutOrder = index
						paintRow(row, row.hover)
						index += 1
					end
				end
			end
			for key, row in pairs(rowCache) do
				if not seenKeys[key] then
					row.button:Destroy()
					rowCache[key] = nil
				end
			end
			listFrame.CanvasSize = UDim2.fromOffset(0, math.max(1, index) * 54)
			emptyLabel.Visible = selectableCount == 0
		end
	end)
end

local saveBrainFromGui: any

saveBrainFromGui = function(ctx: any)
	local saved: any = false
	if ctx.api and type(ctx.api.saveBrain) == "function" then
		local okCall, result = pcall(ctx.api.saveBrain)
		saved = okCall and result == true
	end
	if saved then
		notify(ctx, "Brain data saved.", PAL.Success)
	else
		notify(ctx, "Save unavailable: file access is not enabled in this executor.", PAL.Ember)
	end
end

local formatSeconds: any

formatSeconds = function(v: number): string
	return string.format("%.2fs", v)
end

local formatMillis: any

formatMillis = function(v: number): string
	return string.format("%.3fs", v)
end

local formatPct: any

formatPct = function(v: number): string
	return string.format("%d%%", math.floor(v * 100 + 0.5))
end

local buildBlockHumanLeft: any

buildBlockHumanLeft = function(ctx: any, card: any, config: any)
	makeSlider(ctx, card, 16, 38, 290, {
		label = "REACTION MIN",
		min = 0.04,
		max = 0.30,
		step = 0.01,
		value = config.AutoBlock.ReactionMin,
		height = 24,
		labelH = 10,
		valueSize = 11,
		knob = 10,
		format = formatSeconds,
		get = function()
			return config.AutoBlock.ReactionMin
		end,
		onChanged = function(v: number)
			config.AutoBlock.ReactionMin = v
			if (tonumber(config.AutoBlock.ReactionMax) or 0) < v then
				config.AutoBlock.ReactionMax = v
			end
		end,
	})
	makeSlider(ctx, card, 16, 63, 290, {
		label = "REACTION MAX",
		min = 0.06,
		max = 0.40,
		step = 0.01,
		value = config.AutoBlock.ReactionMax,
		height = 24,
		labelH = 10,
		valueSize = 11,
		knob = 10,
		format = formatSeconds,
		get = function()
			return config.AutoBlock.ReactionMax
		end,
		onChanged = function(v: number)
			config.AutoBlock.ReactionMax = v
			if (tonumber(config.AutoBlock.ReactionMin) or 0) > v then
				config.AutoBlock.ReactionMin = v
			end
		end,
	})
	makeSlider(ctx, card, 16, 88, 290, {
		label = "SLOW CHANCE",
		min = 0,
		max = 0.5,
		step = 0.01,
		value = config.AutoBlock.SlowChance,
		height = 24,
		labelH = 10,
		valueSize = 11,
		knob = 10,
		format = formatPct,
		get = function()
			return config.AutoBlock.SlowChance
		end,
		onChanged = function(v: number)
			config.AutoBlock.SlowChance = v
		end,
	})
	makeSlider(ctx, card, 16, 113, 290, {
		label = "SLOW EXTRA MAX",
		min = 0,
		max = 0.30,
		step = 0.01,
		value = config.AutoBlock.SlowExtraMax,
		height = 24,
		labelH = 10,
		valueSize = 11,
		knob = 10,
		format = formatSeconds,
		get = function()
			return config.AutoBlock.SlowExtraMax
		end,
		onChanged = function(v: number)
			config.AutoBlock.SlowExtraMax = v
		end,
	})
end

local buildBlockHumanRight: any

buildBlockHumanRight = function(ctx: any, card: any, config: any)
	makeSlider(ctx, card, 334, 38, 290, {
		label = "MISS CHANCE",
		min = 0,
		max = 0.30,
		step = 0.01,
		value = config.AutoBlock.MissChance,
		height = 24,
		labelH = 10,
		valueSize = 11,
		knob = 10,
		format = formatPct,
		get = function()
			return config.AutoBlock.MissChance
		end,
		onChanged = function(v: number)
			config.AutoBlock.MissChance = v
		end,
	})
	makeSlider(ctx, card, 334, 63, 290, {
		label = "HOLD JITTER",
		min = 0,
		max = 0.15,
		step = 0.005,
		value = config.AutoBlock.HoldJitter,
		height = 24,
		labelH = 10,
		valueSize = 11,
		knob = 10,
		format = formatMillis,
		get = function()
			return config.AutoBlock.HoldJitter
		end,
		onChanged = function(v: number)
			config.AutoBlock.HoldJitter = v
		end,
	})
	makeSlider(ctx, card, 334, 88, 290, {
		label = "COUNTER MIN DELAY",
		min = 0,
		max = 0.30,
		step = 0.01,
		value = config.AutoBlock.CounterDelayMin,
		height = 24,
		labelH = 10,
		valueSize = 11,
		knob = 10,
		format = formatSeconds,
		get = function()
			return config.AutoBlock.CounterDelayMin
		end,
		onChanged = function(v: number)
			config.AutoBlock.CounterDelayMin = v
			if (tonumber(config.AutoBlock.CounterDelayMax) or 0) < v then
				config.AutoBlock.CounterDelayMax = v
			end
		end,
	})
	makeSlider(ctx, card, 334, 113, 290, {
		label = "COUNTER MAX DELAY",
		min = 0,
		max = 0.40,
		step = 0.01,
		value = config.AutoBlock.CounterDelayMax,
		height = 24,
		labelH = 10,
		valueSize = 11,
		knob = 10,
		format = formatSeconds,
		get = function()
			return config.AutoBlock.CounterDelayMax
		end,
		onChanged = function(v: number)
			config.AutoBlock.CounterDelayMax = v
			if (tonumber(config.AutoBlock.CounterDelayMin) or 0) > v then
				config.AutoBlock.CounterDelayMin = v
			end
		end,
	})
end

local buildBlockHumanCard: any

buildBlockHumanCard = function(ctx: any, page: any, config: any): any
	local humanCard: any = makePanel(ctx, page, 24, 390, 640, 140, { radius = 8 })
	makeLabel({ Parent = humanCard, Position = UDim2.fromOffset(16, 9), Size = UDim2.fromOffset(180, 22), Font = FONT_HEAD, Text = "HUMANIZATION", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	local defaultsButton: any = makeActionButton(ctx, humanCard, 438, 7, 74, 22, "DEFAULTS", "default", function()
		local defaults: any = SSF.Defaults and SSF.Defaults.AutoBlock
		if defaults then
			for key, value in pairs(defaults) do
				if key ~= "Enabled" then
					config.AutoBlock[key] = value
				end
			end
		end
		if ctx.api.autoblock and type(ctx.api.autoblock.setHumanize) == "function" then
			pcall(ctx.api.autoblock.setHumanize, config.AutoBlock.Humanize == true)
		end
		notify(ctx, "Auto block tuning reset to defaults.", PAL.AccentSoft)
		if ctx.refreshAll then
			ctx.refreshAll()
		end
	end, { fontSize = 8, radius = 5 })
	defaultsButton.label.Text = "DEFAULTS"
	makeLabel({ Parent = humanCard, Position = UDim2.fromOffset(514, 13), Size = UDim2.fromOffset(62, 10), Font = FONT_BOLD, Text = "HUMANIZE", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local humanSwitch: any = makeSwitch(ctx, humanCard, 580, 7, {
		w = 44,
		h = 22,
		knob = 16,
		offX = 3,
		onX = 25,
		on = config.AutoBlock.Humanize == true,
		onChanged = function(on: boolean)
			config.AutoBlock.Humanize = on
			if ctx.api.autoblock and type(ctx.api.autoblock.setHumanize) == "function" then
				pcall(ctx.api.autoblock.setHumanize, on)
			end
		end,
	})
	addDivider(humanCard, 16, 34, 608)
	buildBlockHumanLeft(ctx, humanCard, config)
	buildBlockHumanRight(ctx, humanCard, config)
	return humanSwitch
end

local buildBlock: any

buildBlock = function(ctx: any, page: any)
	local config: any = ctx.config
	pageHeader(ctx, page, "03", "BLOCK", "HUMANIZED AUTO BLOCK", "block")

	makeLabel({
		Parent = page,
		Position = UDim2.fromOffset(470, 11),
		Size = UDim2.fromOffset(170, 12),
		Font = FONT_BOLD,
		Text = "BLOCK STATUS",
		TextColor3 = PAL.Dim,
		TextSize = 8,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 5,
	})
	local headerState: any = makeLabel({
		Parent = page,
		Position = UDim2.fromOffset(470, 25),
		Size = UDim2.fromOffset(170, 24),
		Font = FONT_HEAD,
		Text = "OFFLINE",
		TextColor3 = PAL.Dim,
		TextSize = 19,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 5,
	})

	local masterCard: any = makePanel(ctx, page, 24, 82, 640, 70, { tinted = true, radius = 9 })
	addRail(masterCard, 70)
	makeIcon(masterCard, 16, 16, 38, "AB", false, 8)
	makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(68, 8), Size = UDim2.fromOffset(300, 26), Font = FONT_HEAD, Text = "AUTO BLOCK MASTER", TextColor3 = PAL.Text, TextSize = 20, ZIndex = 5 })
	makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(68, 34), Size = UDim2.fromOffset(310, 14), Font = FONT_BODY, Text = "Humanized reactions adapted from Ayer's M1AutoBlock.", TextColor3 = PAL.Muted, TextSize = 9, ZIndex = 5 })
	makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(386, 29), Size = UDim2.fromOffset(42, 11), Font = FONT_BOLD, Text = "HOTKEY", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })
	local keyBadge: any = new("Frame", { Name = "KeyBadge", Active = false, BackgroundColor3 = PAL.BaseDeep, BorderSizePixel = 0, Position = UDim2.fromOffset(430, 23), Size = UDim2.fromOffset(46, 22), ZIndex = 5 }, masterCard)
	rounded(keyBadge, 4)
	stroke(keyBadge, PAL.StrokeSoft, 1)
	local keyBadgeLabel: any = makeLabel({ Parent = keyBadge, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromScale(1, 1), Font = FONT_HEAD, Text = "B", TextColor3 = PAL.AccentSoft, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 6 })
	local masterState: any = makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(514, 23), Size = UDim2.fromOffset(34, 22), Font = FONT_HEAD, Text = "OFF", TextColor3 = PAL.Muted, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local masterSwitch: any = makeSwitch(ctx, masterCard, 556, 19, {
		on = false,
		onChanged = function(on: boolean)
			if type(ctx.api.setAutoBlock) == "function" then
				pcall(ctx.api.setAutoBlock, on)
			end
			if ctx.refreshAll then
				ctx.refreshAll()
			end
		end,
	})

	local triggerCard: any = makePanel(ctx, page, 24, 160, 640, 102, { radius = 8 })
	makeLabel({ Parent = triggerCard, Position = UDim2.fromOffset(16, 9), Size = UDim2.fromOffset(200, 22), Font = FONT_HEAD, Text = "BLOCK TRIGGERS", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	makeLabel({ Parent = triggerCard, Position = UDim2.fromOffset(440, 15), Size = UDim2.fromOffset(184, 11), Font = FONT_BOLD, Text = "WHAT TO REACT TO", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(triggerCard, 16, 34, 608)
	local triggers: any = {
		{ field = "blockM1", label = "M1 PUNCHES" },
		{ field = "blockDash", label = "DASH ATTACKS" },
		{ field = "blockConsecutivePunches", label = "CONSECUTIVE PUNCHES" },
	}
	for index, item in ipairs(triggers) do
		local fieldName: string = item.field
		local column: any = (index - 1) % 3
		local row: any = math.floor((index - 1) / 3)
		local cellX: any = 16 + column * 204
		local cellY: any = 43 + row * 29
		makeMiniToggle(ctx, triggerCard, cellX, cellY, 192, item.label, nil, function()
			return config.AutoBlock[fieldName] == true
		end, function(on: boolean)
			config.AutoBlock[fieldName] = on == true
		end, { compact = true, labelSize = 9 })
	end

	local behaviorCard: any = makePanel(ctx, page, 24, 270, 640, 112, { radius = 8 })
	makeLabel({ Parent = behaviorCard, Position = UDim2.fromOffset(16, 9), Size = UDim2.fromOffset(200, 22), Font = FONT_HEAD, Text = "BEHAVIOR", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	makeLabel({ Parent = behaviorCard, Position = UDim2.fromOffset(440, 15), Size = UDim2.fromOffset(184, 11), Font = FONT_BOLD, Text = "DEFENSE LOGIC", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(behaviorCard, 16, 34, 608)
	local behaviorToggles: any = {
		{ field = "facingCheck", label = "FACING CHECK", sub = "Front arc only" },
		{ field = "autoM1", label = "COUNTER M1", sub = "Reply after block" },
		{ field = "rotate", label = "AUTO ROTATE", sub = "Face the attacker" },
	}
	for index, item in ipairs(behaviorToggles) do
		local fieldName: string = item.field
		local cellX: any = 16 + (index - 1) * 204
		makeMiniToggle(ctx, behaviorCard, cellX, 42, 192, item.label, item.sub, function()
			return config.AutoBlock[fieldName] == true
		end, function(on: boolean)
			config.AutoBlock[fieldName] = on == true
		end)
	end
	makeLabel({ Parent = behaviorCard, Position = UDim2.fromOffset(16, 82), Size = UDim2.fromOffset(120, 12), Font = FONT_BOLD, Text = "ROTATION METHOD", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })
	makeChoiceChip(ctx, behaviorCard, 148, 75, 110, 24, "BodyGyro", function()
		return config.AutoBlock.rotateMethod == "BodyGyro"
	end, function()
		config.AutoBlock.rotateMethod = "BodyGyro"
		if ctx.refreshAll then
			ctx.refreshAll()
		end
	end)
	makeChoiceChip(ctx, behaviorCard, 266, 75, 100, 24, "Camera", function()
		return config.AutoBlock.rotateMethod == "Camera"
	end, function()
		config.AutoBlock.rotateMethod = "Camera"
		if ctx.refreshAll then
			ctx.refreshAll()
		end
	end)
	makeLabel({ Parent = behaviorCard, Position = UDim2.fromOffset(390, 80), Size = UDim2.fromOffset(234, 12), Font = FONT_BODY, Text = "Selects how the body turns toward threats.", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })

	local humanSwitch: any = buildBlockHumanCard(ctx, page, config)

	addRefresher(ctx, function()
		local autoOn: any = config.AutoBlock.Enabled == true
		masterSwitch.set(autoOn, false)
		masterState.Text = autoOn and "ON" or "OFF"
		masterState.TextColor3 = autoOn and PAL.AccentSoft or PAL.Muted
		keyBadgeLabel.Text = keyLabel(config.Keys.AutoBlock)
		headerState.Text = autoOn and "ACTIVE" or "OFFLINE"
		headerState.TextColor3 = autoOn and PAL.AccentSoft or PAL.Dim
		humanSwitch.set(config.AutoBlock.Humanize == true, false)
	end)
end
local BRAIN_FOCUS_CATS: any = { "sideDashes", "dashes", "combos", "normalPunch", "consecutivePunches", "shove", "uppercut" }

local brainLearnAll: any

brainLearnAll = function(config: any): boolean
	return config.Brain.LearnEverything ~= false
end

local brainEnsureFocusTypes: any

brainEnsureFocusTypes = function(config: any): any
	if type(config.Brain.TrainTypes) ~= "table" then
		config.Brain.TrainTypes = {}
	end
	return config.Brain.TrainTypes
end

local brainLearnEverything: any

brainLearnEverything = function(ctx: any, config: any)
	config.Brain.LearnEverything = true
	local types: any = brainEnsureFocusTypes(config)
	for _, cat in ipairs(BRAIN_FOCUS_CATS) do
		types[cat] = true
	end
	if ctx.refreshAll then
		ctx.refreshAll()
	end
end

local brainCategoryActive: any

brainCategoryActive = function(config: any, cat: string): boolean
	if brainLearnAll(config) then
		return true
	end
	local types: any = config.Brain.TrainTypes
	return type(types) == "table" and types[cat] == true
end

local brainFocusStatus: any

brainFocusStatus = function(config: any): string
	if brainLearnAll(config) then
		return "ALL CATEGORIES"
	end
	local selected: any = 0
	local types: any = config.Brain.TrainTypes
	if type(types) == "table" then
		for _, cat in ipairs(BRAIN_FOCUS_CATS) do
			if types[cat] == true then
				selected += 1
			end
		end
	end
	return string.format("%d / %d SELECTED", selected, #BRAIN_FOCUS_CATS)
end

local brainToggleFocusCategory: any

brainToggleFocusCategory = function(ctx: any, config: any, cat: string)
	local types: any = brainEnsureFocusTypes(config)
	if brainLearnAll(config) then
		config.Brain.LearnEverything = false
		for _, key in ipairs(BRAIN_FOCUS_CATS) do
			types[key] = key == cat
		end
	else
		types[cat] = not (types[cat] == true)
		local allSelected: any = true
		for _, key in ipairs(BRAIN_FOCUS_CATS) do
			if types[key] ~= true then
				allSelected = false
				break
			end
		end
		if allSelected then
			config.Brain.LearnEverything = true
		end
	end
	if ctx.refreshAll then
		ctx.refreshAll()
	end
end

local refreshBrainPanelState: any

refreshBrainPanelState = function(ctx: any, config: any, refs: any)
	local fightOn: any = config.Fights.Enabled == true
	local trainingOn: any = config.Brain.Training == true
	refs.trainingSwitch.set(trainingOn, false)
	refs.trainingState.Text = trainingOn and "ON" or "OFF"
	refs.trainingState.TextColor3 = trainingOn and PAL.Success or PAL.Muted

	local recStats: any = {}
	local api: any = ctx.api
	if api and api.recorder and type(api.recorder.getStats) == "function" then
		local okRec, resultRec = pcall(api.recorder.getStats)
		if okRec and type(resultRec) == "table" then
			recStats = resultRec
		end
	end
	local recorderOn: any = config.Recorder ~= nil and config.Recorder.Enabled == true
	local recordingNow: any = recStats.recording == true
	refs.recSwitch.set(recorderOn, false)
	if not recorderOn then
		refs.recState.Text = "OFF"
		refs.recState.TextColor3 = PAL.Muted
	elseif recordingNow then
		refs.recState.Text = "REC"
		refs.recState.TextColor3 = PAL.Success
	else
		refs.recState.Text = "PAUSED"
		refs.recState.TextColor3 = PAL.AccentSoft
	end

	refs.headerState.Text = fightOn and (trainingOn and "TRAINING" or "FIGHTING") or "IDLE"
	refs.headerState.TextColor3 = fightOn and (trainingOn and PAL.Success or PAL.AccentSoft) or PAL.Dim
	refs.focusHint.Text = brainFocusStatus(config)

	local now: any = os.clock()
	refs.resetButton.setText(now < (ctx.resetArmedUntil or 0) and "CONFIRM RESET" or "RESET LEARNING")
	refs.clearButton.setText(now < (ctx.recorderClearArmedUntil or 0) and "CONFIRM CLEAR" or "CLEAR MY INPUTS")
	local recLine: any = recorderOn and (recordingNow and "recording" or "paused in fight") or "recorder off"
	refs.actionHint.Text = string.format(
		"%s | %d inputs, %d patterns | %s",
		trainingOn and "Learning ON" or "Learning PAUSED",
		math.floor(tonumber(recStats.events) or 0),
		math.floor(tonumber(recStats.patterns) or 0),
		recLine
	)
	refs.actionHint.TextColor3 = trainingOn and PAL.Success or PAL.Dim
end

local refreshBrainPanelStats: any

refreshBrainPanelStats = function(ctx: any, statLabels: any)
	local stats: any = readBrainStats(ctx)
	statLabels.fights.Text = tostring(roundValue(stats.fights or 0))
	statLabels.wins.Text = tostring(roundValue(stats.wins or 0))
	statLabels.losses.Text = tostring(roundValue(stats.losses or 0))
	statLabels.kills.Text = tostring(roundValue(stats.kills or 0))
	statLabels.deaths.Text = tostring(roundValue(stats.deaths or 0))
	statLabels.damageDealt.Text = formatCount(stats.damageDealt or 0)
	local avg: any = tonumber(stats.avgReward) or 0
	statLabels.avgReward.Text = formatReward(avg)
	if avg > 0 then
		statLabels.avgReward.TextColor3 = PAL.Success
	elseif avg < 0 then
		statLabels.avgReward.TextColor3 = PAL.AccentSoft
	else
		statLabels.avgReward.TextColor3 = PAL.Text
	end
	statLabels.contextCount.Text = tostring(roundValue(stats.contextCount or 0))
	local lastPlan: any = stats.lastPlan
	if type(lastPlan) == "string" and lastPlan ~= "" and lastPlan ~= "none" then
		statLabels.lastPlan.Text = truncate(lastPlan, 16)
		statLabels.lastPlan.TextColor3 = PAL.AccentSoft
	else
		statLabels.lastPlan.Text = "--"
		statLabels.lastPlan.TextColor3 = PAL.Dim
	end
end

local refreshBrainPanelPlans: any

refreshBrainPanelPlans = function(ctx: any, contextLabel: any, planRows: any, planEmpty: any, rowCount: number)
	local stats: any = readBrainStats(ctx)
	contextLabel.Text = "CONTEXT " .. tostring(roundValue(stats.contextCount or 0))

	local scores: any = {}
	local api: any = ctx.api
	if api and api.brain and type(api.brain.getPlanScores) == "function" then
		local okScores, result = pcall(api.brain.getPlanScores)
		if okScores and type(result) == "table" then
			scores = result
		end
	end
	table.sort(scores, function(a: any, b: any): boolean
		return (tonumber(a.ucb) or 0) > (tonumber(b.ucb) or 0)
	end)
	planEmpty.Visible = #scores == 0
	for index = 1, rowCount do
		local row: any = planRows[index]
		local entry: any = scores[index]
		if entry then
			row.root.Visible = true
			row.root.BackgroundTransparency = index == 1 and 0.78 or 1
			local eligible: any = entry.eligible == true
			row.name.Text = tostring(entry.name or entry.id or "plan")
			row.name.TextColor3 = eligible and PAL.Text or PAL.Dim
			row.plays.Text = tostring(roundValue(entry.plays or 0))
			row.plays.TextColor3 = eligible and PAL.Muted or PAL.Dim
			row.mean.Text = string.format("%+.2f", tonumber(entry.mean) or 0)
			row.mean.TextColor3 = (tonumber(entry.mean) or 0) >= 0 and PAL.Text or PAL.AccentSoft
			row.ucb.Text = string.format("%+.2f", tonumber(entry.ucb) or 0)
			row.ucb.TextColor3 = eligible and PAL.AccentSoft or PAL.Dim
			row.dot.BackgroundColor3 = eligible and PAL.Success or PAL.Dim
		else
			row.root.Visible = false
		end
	end
end

local refreshBrainPanel: any

refreshBrainPanel = function(ctx: any, config: any, refs: any)
	refreshBrainPanelState(ctx, config, refs)
	refreshBrainPanelStats(ctx, refs.statLabels)
	refreshBrainPanelPlans(ctx, refs.contextLabel, refs.planRows, refs.planEmpty, refs.rowCount)
end

local buildBrain: any

buildBrain = function(ctx: any, page: any)
	local config: any = ctx.config
	pageHeader(ctx, page, "04", "BRAIN", "SELF-LEARNING FIGHT PLANNER", "brain")

	makeLabel({
		Parent = page,
		Position = UDim2.fromOffset(470, 11),
		Size = UDim2.fromOffset(170, 12),
		Font = FONT_BOLD,
		Text = "BRAIN STATE",
		TextColor3 = PAL.Dim,
		TextSize = 8,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 5,
	})
	local headerState: any = makeLabel({
		Parent = page,
		Position = UDim2.fromOffset(470, 25),
		Size = UDim2.fromOffset(170, 24),
		Font = FONT_HEAD,
		Text = "IDLE",
		TextColor3 = PAL.Dim,
		TextSize = 19,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 5,
	})

	local trainingCard: any = makePanel(ctx, page, 24, 76, 640, 82, { tinted = true, radius = 9 })
	addRail(trainingCard, 82)
	makeIcon(trainingCard, 16, 19, 40, "BR", true, 8)
	makeLabel({ Parent = trainingCard, Position = UDim2.fromOffset(68, 8), Size = UDim2.fromOffset(120, 22), Font = FONT_HEAD, Text = "TRAINING MODE", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	makeLabel({ Parent = trainingCard, Position = UDim2.fromOffset(68, 31), Size = UDim2.fromOffset(120, 46), Font = FONT_BODY, Text = "ON updates plan values after every fight. OFF freezes learning.", TextColor3 = PAL.Muted, TextSize = 9, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 5 })
	local trainingState: any = makeLabel({ Parent = trainingCard, Position = UDim2.fromOffset(190, 25), Size = UDim2.fromOffset(46, 22), Font = FONT_HEAD, Text = "OFF", TextColor3 = PAL.Muted, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local trainingSwitch: any = makeSwitch(ctx, trainingCard, 242, 23, {
		on = false,
		onChanged = function(on: boolean)
			if type(ctx.api.setTraining) == "function" then
				pcall(ctx.api.setTraining, on)
			end
			if ctx.refreshAll then
				ctx.refreshAll()
			end
		end,
	})

	new("Frame", {
		Name = "CardSplit",
		Active = false,
		BackgroundColor3 = PAL.StrokeSoft,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(320, 14),
		Size = UDim2.fromOffset(1, 50),
		ZIndex = 4,
	}, trainingCard)

	makeIcon(trainingCard, 336, 19, 40, "IN", true, 8)
	makeLabel({ Parent = trainingCard, Position = UDim2.fromOffset(388, 8), Size = UDim2.fromOffset(120, 22), Font = FONT_HEAD, Text = "LEARN FROM ME", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	makeLabel({ Parent = trainingCard, Position = UDim2.fromOffset(388, 31), Size = UDim2.fromOffset(120, 46), Font = FONT_BODY, Text = "ON records your manual inputs and mines combo rhythms to bias the brain.", TextColor3 = PAL.Muted, TextSize = 9, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 5 })
	local recState: any = makeLabel({ Parent = trainingCard, Position = UDim2.fromOffset(510, 25), Size = UDim2.fromOffset(46, 22), Font = FONT_HEAD, Text = "OFF", TextColor3 = PAL.Muted, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local recSwitch: any = makeSwitch(ctx, trainingCard, 562, 23, {
		on = false,
		onChanged = function(on: boolean)
			if type(ctx.api.setRecorder) == "function" then
				pcall(ctx.api.setRecorder, on)
			end
			if ctx.refreshAll then
				ctx.refreshAll()
			end
		end,
	})

	local focusCard: any = makePanel(ctx, page, 24, 162, 640, 82, { radius = 8 })
	makeLabel({ Parent = focusCard, Position = UDim2.fromOffset(16, 8), Size = UDim2.fromOffset(240, 18), Font = FONT_HEAD, Text = "TRAINING FOCUS", TextColor3 = PAL.Text, TextSize = 14, ZIndex = 5 })
	local focusHint: any = makeLabel({ Parent = focusCard, Position = UDim2.fromOffset(300, 10), Size = UDim2.fromOffset(324, 12), Font = FONT_BOLD, Text = brainFocusStatus(config), TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(focusCard, 16, 27, 608)
	makeChoiceChip(ctx, focusCard, 16, 34, 204, 21, "LEARN EVERYTHING", function()
		return brainLearnAll(config)
	end, function()
		brainLearnEverything(ctx, config)
	end)
	makeChoiceChip(ctx, focusCard, 228, 34, 140, 21, "SIDE DASHES", function(): boolean
		return brainCategoryActive(config, "sideDashes")
	end, function()
		brainToggleFocusCategory(ctx, config, "sideDashes")
	end)
	makeChoiceChip(ctx, focusCard, 376, 34, 124, 21, "DASHES", function(): boolean
		return brainCategoryActive(config, "dashes")
	end, function()
		brainToggleFocusCategory(ctx, config, "dashes")
	end)
	makeChoiceChip(ctx, focusCard, 508, 34, 116, 21, "COMBOS", function(): boolean
		return brainCategoryActive(config, "combos")
	end, function()
		brainToggleFocusCategory(ctx, config, "combos")
	end)
	makeChoiceChip(ctx, focusCard, 16, 58, 146, 21, "NORMAL PUNCH", function(): boolean
		return brainCategoryActive(config, "normalPunch")
	end, function()
		brainToggleFocusCategory(ctx, config, "normalPunch")
	end)
	makeChoiceChip(ctx, focusCard, 170, 58, 134, 21, "CONSEC. PUNCHES", function(): boolean
		return brainCategoryActive(config, "consecutivePunches")
	end, function()
		brainToggleFocusCategory(ctx, config, "consecutivePunches")
	end)
	makeChoiceChip(ctx, focusCard, 312, 58, 158, 21, "SHOVE", function(): boolean
		return brainCategoryActive(config, "shove")
	end, function()
		brainToggleFocusCategory(ctx, config, "shove")
	end)
	makeChoiceChip(ctx, focusCard, 478, 58, 146, 21, "UPPERCUT", function(): boolean
		return brainCategoryActive(config, "uppercut")
	end, function()
		brainToggleFocusCategory(ctx, config, "uppercut")
	end)

	local tuneCard: any = makePanel(ctx, page, 24, 250, 640, 92, { radius = 8 })
	makeLabel({ Parent = tuneCard, Position = UDim2.fromOffset(16, 6), Size = UDim2.fromOffset(220, 22), Font = FONT_HEAD, Text = "LEARNING TUNING", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	makeLabel({ Parent = tuneCard, Position = UDim2.fromOffset(480, 13), Size = UDim2.fromOffset(144, 11), Font = FONT_BOLD, Text = "CONFIG.BRAIN", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(tuneCard, 16, 30, 608)

	local tuneColumns: any = {
		{ field = "LearningRate", label = "LEARNING RATE", min = 0.05, max = 0.9, step = 0.05, format = "%.2f" },
		{ field = "Exploration", label = "EXPLORATION", min = 0, max = 0.3, step = 0.01, format = "%.2f" },
		{ field = "APMLimit", label = "APM LIMIT", min = 60, max = 600, step = 10, format = "%.0f" },
		{ field = "SaveEvery", label = "SAVE EVERY", min = 5, max = 100, step = 1, format = "%.0f" },
	}
	for index, item in ipairs(tuneColumns) do
		local fieldName: string = item.field
		local pattern: string = item.format
		makeSlider(ctx, tuneCard, 16 + (index - 1) * 156, 36, 140, {
			label = item.label,
			min = item.min,
			max = item.max,
			step = item.step,
			value = config.Brain[fieldName],
			height = 30,
			labelH = 12,
			labelSize = 8,
			valueSize = 11,
			valueW = 42,
			knob = 11,
			format = function(v: number): string
				return string.format(pattern, v)
			end,
			get = function()
				return config.Brain[fieldName]
			end,
			onChanged = function(v: number)
				config.Brain[fieldName] = v
			end,
		})
	end
	makeLabel({ Parent = tuneCard, Position = UDim2.fromOffset(16, 72), Size = UDim2.fromOffset(608, 12), Font = FONT_BODY, Text = "Learning rate scales value updates. Exploration adds controlled variety. APM limit caps humanized actions per minute.", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })

	local statsCard: any = makePanel(ctx, page, 24, 348, 252, 144, { radius = 8 })
	makeLabel({ Parent = statsCard, Position = UDim2.fromOffset(14, 10), Size = UDim2.fromOffset(22, 16), Font = FONT_HEAD, Text = "01", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = statsCard, Position = UDim2.fromOffset(36, 8), Size = UDim2.fromOffset(140, 22), Font = FONT_HEAD, Text = "LIVE STATS", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	makeLabel({ Parent = statsCard, Position = UDim2.fromOffset(160, 14), Size = UDim2.fromOffset(78, 11), Font = FONT_BOLD, Text = "SESSION", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(statsCard, 14, 33, 224)

	local statDefs: any = {
		{ key = "fights", label = "FIGHTS" },
		{ key = "wins", label = "WINS" },
		{ key = "losses", label = "LOSSES" },
		{ key = "kills", label = "KILLS" },
		{ key = "deaths", label = "DEATHS" },
		{ key = "damageDealt", label = "DAMAGE DEALT" },
		{ key = "avgReward", label = "AVG REWARD" },
		{ key = "contextCount", label = "CONTEXTS" },
		{ key = "lastPlan", label = "LAST PLAN" },
	}
	local statLabels: any = {}
	for index, item in ipairs(statDefs) do
		local rowY: any = 38 + (index - 1) * 11
		makeLabel({ Parent = statsCard, Position = UDim2.fromOffset(14, rowY + 1), Size = UDim2.fromOffset(96, 11), Font = FONT_BOLD, Text = item.label, TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })
		statLabels[item.key] = makeLabel({ Parent = statsCard, Position = UDim2.fromOffset(112, rowY), Size = UDim2.fromOffset(126, 11), Font = FONT_HEAD, Text = "--", TextColor3 = PAL.Text, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 })
	end

	local plansCard: any = makePanel(ctx, page, 284, 348, 380, 144, { radius = 8 })
	makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(14, 10), Size = UDim2.fromOffset(22, 16), Font = FONT_HEAD, Text = "02", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(36, 8), Size = UDim2.fromOffset(170, 22), Font = FONT_HEAD, Text = "PLAN SCORES", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	local contextLabel: any = makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(228, 15), Size = UDim2.fromOffset(138, 11), Font = FONT_BOLD, Text = "CONTEXT 0", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(plansCard, 14, 33, 352)

	makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(16, 38), Size = UDim2.fromOffset(120, 10), Font = FONT_BOLD, Text = "PLAN", TextColor3 = PAL.Dim, TextSize = 7, ZIndex = 5 })
	makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(166, 38), Size = UDim2.fromOffset(36, 10), Font = FONT_BOLD, Text = "PLAYS", TextColor3 = PAL.Dim, TextSize = 7, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(204, 38), Size = UDim2.fromOffset(48, 10), Font = FONT_BOLD, Text = "MEAN", TextColor3 = PAL.Dim, TextSize = 7, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(254, 38), Size = UDim2.fromOffset(48, 10), Font = FONT_BOLD, Text = "UCB", TextColor3 = PAL.Dim, TextSize = 7, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })

	local ROW_COUNT: any = 18
	local ROW_H: any = 17
	local planScroll: any = new("ScrollingFrame", {
		Name = "PlanScores",
		Active = true,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 49),
		Size = UDim2.fromOffset(356, 90),
		CanvasSize = UDim2.new(0, 0, 0, ROW_COUNT * ROW_H + 4),
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = PAL.Accent,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ZIndex = 5,
	}, plansCard)

	local planRows: any = {}
	for index = 1, ROW_COUNT do
		local row: any = new("Frame", {
			Name = "PlanRow" .. tostring(index),
			Active = false,
			BackgroundColor3 = PAL.AccentTint,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, (index - 1) * ROW_H),
			Size = UDim2.fromOffset(344, ROW_H - 1),
			ZIndex = 5,
		}, planScroll)
		rounded(row, 3)
		local nameLabel: any = makeLabel({ Parent = row, Position = UDim2.fromOffset(5, 2), Size = UDim2.fromOffset(146, 13), Font = FONT_BOLD, Text = "", TextColor3 = PAL.Text, TextSize = 8, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 6 })
		local playsLabel: any = makeLabel({ Parent = row, Position = UDim2.fromOffset(154, 2), Size = UDim2.fromOffset(36, 13), Font = FONT_HEAD, Text = "0", TextColor3 = PAL.Muted, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 })
		local meanLabel: any = makeLabel({ Parent = row, Position = UDim2.fromOffset(192, 2), Size = UDim2.fromOffset(48, 13), Font = FONT_HEAD, Text = "+0.00", TextColor3 = PAL.Text, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 })
		local ucbLabel: any = makeLabel({ Parent = row, Position = UDim2.fromOffset(242, 2), Size = UDim2.fromOffset(48, 13), Font = FONT_HEAD, Text = "+0.00", TextColor3 = PAL.AccentSoft, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 })
		local dot: any = new("Frame", { Name = "Eligible", Active = false, BackgroundColor3 = PAL.Dim, BorderSizePixel = 0, Position = UDim2.fromOffset(300, 5), Size = UDim2.fromOffset(5, 5), ZIndex = 6 }, row)
		rounded(dot, 3)
		planRows[index] = { root = row, name = nameLabel, plays = playsLabel, mean = meanLabel, ucb = ucbLabel, dot = dot }
	end
	local planEmpty: any = makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(18, 60), Size = UDim2.fromOffset(330, 28), Font = FONT_BODY, Text = "No plan scores yet. Enable the fight brain to start learning.", TextColor3 = PAL.Dim, TextSize = 9, TextWrapped = true, Visible = false, ZIndex = 7 })

	makeActionButton(ctx, page, 24, 496, 132, 36, "SAVE BRAIN", "accent", function()
		saveBrainFromGui(ctx)
	end, { fontSize = 10 })
	local resetButton: any = makeActionButton(ctx, page, 164, 496, 148, 36, "RESET LEARNING", "danger", function()
		local now: any = os.clock()
		if now < (ctx.resetArmedUntil or 0) then
			ctx.resetArmedUntil = 0
			local cleared: any = false
			if type(ctx.api.resetBrain) == "function" then
				local ok, result = pcall(ctx.api.resetBrain)
				cleared = ok and result == true
			end
			notify(ctx, cleared and "Learning data reset." or "Could not reset learning data.", cleared and PAL.Ember or PAL.Dim)
			if ctx.refreshAll then
				ctx.refreshAll()
			end
		else
			ctx.resetArmedUntil = now + 2.5
			notify(ctx, "Click RESET LEARNING again to confirm.", PAL.Ember)
			if ctx.refreshAll then
				ctx.refreshAll()
			end
		end
	end, { fontSize = 10 })
	local clearButton: any = makeActionButton(ctx, page, 320, 496, 148, 36, "CLEAR MY INPUTS", "danger", function()
		local now: any = os.clock()
		if now < (ctx.recorderClearArmedUntil or 0) then
			ctx.recorderClearArmedUntil = 0
			local cleared: any = true
			if type(ctx.api.clearRecording) == "function" then
				local ok, result = pcall(ctx.api.clearRecording)
				cleared = ok and result == true
			end
			notify(ctx, cleared and "Saved inputs cleared." or "Could not clear saved inputs.", cleared and PAL.Ember or PAL.Dim)
			if ctx.refreshAll then
				ctx.refreshAll()
			end
		else
			ctx.recorderClearArmedUntil = now + 2.5
			notify(ctx, "Click CLEAR MY INPUTS again to confirm.", PAL.Ember)
			if ctx.refreshAll then
				ctx.refreshAll()
			end
		end
	end, { fontSize = 9 })
	local actionHint: any = makeLabel({ Parent = page, Position = UDim2.fromOffset(476, 497), Size = UDim2.fromOffset(188, 34), Font = FONT_BODY, Text = "", TextColor3 = PAL.Dim, TextSize = 8, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Right, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 5 })

	local refs: any = {
		trainingSwitch = trainingSwitch,
		trainingState = trainingState,
		recSwitch = recSwitch,
		recState = recState,
		headerState = headerState,
		focusHint = focusHint,
		resetButton = resetButton,
		clearButton = clearButton,
		actionHint = actionHint,
		statLabels = statLabels,
		contextLabel = contextLabel,
		planRows = planRows,
		planEmpty = planEmpty,
		rowCount = ROW_COUNT,
	}
	addRefresher(ctx, function()
		refreshBrainPanel(ctx, config, refs)
	end)
end

local extrasModule: any

extrasModule = function(ctx: any): any
	local api: any = ctx.api
	if api and type(api.extras) == "table" then
		return api.extras
	end
	local root: any = SSF
	if root and type(root.Extras) == "table" then
		return root.Extras
	end
	return nil
end

local extrasRead: any

extrasRead = function(ctx: any, method: string): any
	local mod: any = extrasModule(ctx)
	if mod == nil or type(mod[method]) ~= "function" then
		return nil
	end
	local ok, result = pcall(mod[method])
	if ok and type(result) == "table" then
		return result
	end
	return nil
end

local extrasCall: any

extrasCall = function(ctx: any, method: string, ...: any): (boolean, any, any)
	local mod: any = extrasModule(ctx)
	if mod == nil or type(mod[method]) ~= "function" then
		return false, nil, nil
	end
	local packed: any = table.pack(pcall(mod[method], ...))
	if packed[1] ~= true then
		return false, nil, nil
	end
	return true, packed[2], packed[3]
end

local extrasFinish: any

extrasFinish = function(ctx: any, ok: boolean, message: string, color: Color3?)
	notify(ctx, message, color or (ok and PAL.Success or PAL.Ember))
	if ctx.refreshAll then
		ctx.refreshAll()
	end
end

local extrasKeybindReport: any

extrasKeybindReport = function(ctx: any): any
	return extrasRead(ctx, "keybindReport")
end

local extrasKeybindHint: any

extrasKeybindHint = function(ctx: any): (string, Color3)
	local report: any = extrasKeybindReport(ctx)
	if report == nil then
		return "KEYBIND REPORT UNAVAILABLE", PAL.Dim
	end
	if report.valid == false then
		return truncate(string.upper(tostring(report.summary or "KEYBIND CONFLICT")), 64), PAL.AccentSoft
	end
	return "NO KEYBIND CONFLICTS - CLICK A KEYCAP, THEN PRESS A KEY", PAL.Dim
end

local extrasInvoke: any

extrasInvoke = function(ctx: any, method: string, failLabel: string, ...: any): (boolean, any, any)
	local okCall, first, second = extrasCall(ctx, method, ...)
	if not okCall then
		extrasFinish(ctx, false, failLabel .. " is unavailable in this build.", PAL.Ember)
		return false, nil, nil
	end
	local ok: any = first == true
	local message: any = type(second) == "string" and second or (ok and (failLabel .. " complete.") or (failLabel .. " failed."))
	extrasFinish(ctx, ok, message, ok and PAL.Success or PAL.Ember)
	return true, first, second
end

local extrasApplyProfile: any

extrasApplyProfile = function(ctx: any, id: string, label: string)
	local okCall, success, message = extrasCall(ctx, "applyProfile", id)
	if not okCall then
		local api: any = ctx.api
		if api and type(api.applyProfile) == "function" then
			local okApi, applied = pcall(api.applyProfile, id)
			okCall = true
			success = okApi and applied == true
			message = success and ("Applied " .. label .. " profile. Masters stay off.") or "Profile apply failed."
		end
	end
	if not okCall then
		extrasFinish(ctx, false, "Profile apply is unavailable in this build.", PAL.Ember)
		return
	end
	local ok: any = success == true
	local text: any = type(message) == "string" and message or (ok and ("Applied " .. label .. " profile.") or "Profile apply failed.")
	extrasFinish(ctx, ok, text, ok and PAL.Success or PAL.Ember)
end

local extrasSaveConfig: any

extrasSaveConfig = function(ctx: any)
	local okCall, success = extrasCall(ctx, "saveConfig")
	if not okCall then
		local api: any = ctx.api
		if api and type(api.saveConfig) == "function" then
			local okApi, saved = pcall(api.saveConfig)
			okCall = true
			success = okApi and saved == true
		end
	end
	if not okCall then
		extrasFinish(ctx, false, "Config save is unavailable in this build.", PAL.Ember)
		return
	end
	local ok: any = success == true
	extrasFinish(ctx, ok, ok and "Config saved to disk." or "Config save failed.", ok and PAL.Success or PAL.Ember)
end

local extrasResetConfig: any

extrasResetConfig = function(ctx: any)
	local okCall, success = extrasCall(ctx, "resetPreferences")
	if not okCall then
		local api: any = ctx.api
		if api and type(api.resetConfig) == "function" then
			local okApi, done = pcall(api.resetConfig)
			okCall = true
			success = okApi and done == true
		end
	end
	if not okCall then
		extrasFinish(ctx, false, "Config reset is unavailable in this build.", PAL.Ember)
		return
	end
	local ok: any = success == true
	extrasFinish(ctx, ok, ok and "Extras preferences reset to defaults." or "Config reset failed.", ok and PAL.Success or PAL.Ember)
end

local extrasSyncFlag: any

extrasSyncFlag = function(config: any, field: string, result: any)
	if result == nil then
		return
	end
	if type(config.Extras) ~= "table" then
		config.Extras = {}
	end
	config.Extras[field] = result == true
end

local buildSettings: any

buildSettings = function(ctx: any, page: any)
	local config: any = ctx.config
	pageHeader(ctx, page, "06", "SETTINGS", "INPUTS AND INTERFACE", "settings")

	makeLabel({ Parent = page, Position = UDim2.fromOffset(470, 11), Size = UDim2.fromOffset(170, 12), Font = FONT_BOLD, Text = "BUILD VERSION", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	makeLabel({ Parent = page, Position = UDim2.fromOffset(470, 25), Size = UDim2.fromOffset(170, 24), Font = FONT_HEAD, Text = "v" .. SSF.Version, TextColor3 = PAL.AccentSoft, TextSize = 19, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })

	local keysCard: any = makePanel(ctx, page, 24, 82, 640, 152, { radius = 8 })
	makeLabel({ Parent = keysCard, Position = UDim2.fromOffset(16, 10), Size = UDim2.fromOffset(22, 16), Font = FONT_HEAD, Text = "01", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = keysCard, Position = UDim2.fromOffset(40, 8), Size = UDim2.fromOffset(200, 22), Font = FONT_HEAD, Text = "KEYBINDS", TextColor3 = PAL.Text, TextSize = 17, ZIndex = 5 })
	local keybindHint: any = makeLabel({ Parent = keysCard, Position = UDim2.fromOffset(236, 12), Size = UDim2.fromOffset(388, 12), Font = FONT_BOLD, Text = "NO KEYBIND CONFLICTS - CLICK A KEYCAP, THEN PRESS A KEY", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(keysCard, 16, 36, 608)
	addRefresher(ctx, function()
		local hintText, hintColor = extrasKeybindHint(ctx)
		keybindHint.Text = hintText
		keybindHint.TextColor3 = hintColor
	end)

	local keybindDefs: any = {
		{ target = "Toggle", title = "TOGGLE ENGINE", desc = "Arm or disarm the fight brain and auto block.", active = function()
			return config.Fights.Enabled == true
		end },
		{ target = "Gui", title = "SHOW / HIDE GUI", desc = "Hide the panel to the S&S chip and bring it back.", active = function()
			return false
		end },
		{ target = "AutoBlock", title = "AUTO BLOCK", desc = "Toggle only the humanized auto block.", active = function()
			return config.AutoBlock.Enabled == true
		end },
	}
	for index, item in ipairs(keybindDefs) do
		local target: string = item.target
		local rowY: any = 46 + (index - 1) * 36
		makeLabel({ Parent = keysCard, Position = UDim2.fromOffset(16, rowY + 2), Size = UDim2.fromOffset(330, 14), Font = FONT_BOLD, Text = item.title, TextColor3 = PAL.Text, TextSize = 10, ZIndex = 5 })
		makeLabel({ Parent = keysCard, Position = UDim2.fromOffset(16, rowY + 17), Size = UDim2.fromOffset(360, 12), Font = FONT_BODY, Text = item.desc, TextColor3 = PAL.Dim, TextSize = 9, ZIndex = 5 })
		local captureHint: any = makeLabel({ Parent = keysCard, Position = UDim2.fromOffset(380, rowY + 11), Size = UDim2.fromOffset(104, 10), Font = FONT_BOLD, Text = "PRESS A KEY", TextColor3 = PAL.AccentSoft, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, Visible = false, ZIndex = 5 })
		makeKeybindButton(ctx, keysCard, 494, rowY, 130, 32, {
			fontSize = 15,
			getText = function(): string
				return keyLabel(config.Keys[target])
			end,
			getState = function(): string
				if ctx.captureTarget == target then
					return "capturing"
				end
				if item.active() then
					return "active"
				end
				return "idle"
			end,
			onClick = function()
				toggleCapture(ctx, target)
			end,
		})
		addRefresher(ctx, function()
			captureHint.Visible = ctx.captureTarget == target
		end)
	end

	local interfaceCard: any = makePanel(ctx, page, 24, 242, 312, 130, { radius = 8 })
	makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(14, 10), Size = UDim2.fromOffset(22, 16), Font = FONT_HEAD, Text = "02", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(36, 8), Size = UDim2.fromOffset(140, 22), Font = FONT_HEAD, Text = "INTERFACE", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	addDivider(interfaceCard, 14, 34, 284)
	makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(14, 40), Size = UDim2.fromOffset(180, 13), Font = FONT_BOLD, Text = "STATUS HUD OVERLAY", TextColor3 = PAL.Text, TextSize = 9, ZIndex = 5 })
	makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(14, 53), Size = UDim2.fromOffset(190, 12), Font = FONT_BODY, Text = "Live status and ping while playing.", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 6 })
	local hudStateLabel: any = makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(202, 45), Size = UDim2.fromOffset(38, 12), Font = FONT_BOLD, Text = "OFF", TextColor3 = PAL.Muted, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local hudSwitch: any = makeSwitch(ctx, interfaceCard, 252, 40, {
		w = 44,
		h = 22,
		knob = 16,
		offX = 3,
		onX = 25,
		on = false,
		onChanged = function(on: boolean)
			if ctx.setHud then
				ctx.setHud(on)
			end
		end,
	})
	addDivider(interfaceCard, 14, 66, 284)
	makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(14, 72), Size = UDim2.fromOffset(180, 13), Font = FONT_BOLD, Text = "BACKGROUND DOT MATRIX", TextColor3 = PAL.Text, TextSize = 9, ZIndex = 5 })
	makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(14, 85), Size = UDim2.fromOffset(190, 12), Font = FONT_BODY, Text = "Animated grid, glow and energy bolts.", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 6 })
	local dotsStateLabel: any = makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(202, 77), Size = UDim2.fromOffset(38, 12), Font = FONT_BOLD, Text = "ON", TextColor3 = PAL.Success, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local dotsSwitch: any = makeSwitch(ctx, interfaceCard, 252, 72, {
		w = 44,
		h = 22,
		knob = 16,
		offX = 3,
		onX = 25,
		on = true,
		onChanged = function(on: boolean)
			if ctx.setDots then
				ctx.setDots(on)
			end
		end,
	})
	local interfaceHint: any = makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(14, 104), Size = UDim2.fromOffset(284, 20), Font = FONT_BODY, Text = "", TextColor3 = PAL.Dim, TextSize = 8, TextWrapped = true, ZIndex = 5 })
	addRefresher(ctx, function()
		local hudOn: any = ctx.options.hud == true
		hudSwitch.set(hudOn, false)
		hudStateLabel.Text = hudOn and "ON" or "OFF"
		hudStateLabel.TextColor3 = hudOn and PAL.Success or PAL.Muted
		local dotsOn: any = ctx.options.dots ~= false
		dotsSwitch.set(dotsOn, false)
		dotsStateLabel.Text = dotsOn and "ON" or "OFF"
		dotsStateLabel.TextColor3 = dotsOn and PAL.Success or PAL.Muted
		interfaceHint.Text = "GUI key: " .. keyLabel(config.Keys.Gui) .. ". Hidden panel leaves the S&S chip on screen."
	end)

	local licenseCard: any = makePanel(ctx, page, 344, 242, 320, 130, { radius = 8 })
	makeLabel({ Parent = licenseCard, Position = UDim2.fromOffset(14, 10), Size = UDim2.fromOffset(22, 16), Font = FONT_HEAD, Text = "03", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = licenseCard, Position = UDim2.fromOffset(36, 8), Size = UDim2.fromOffset(240, 22), Font = FONT_HEAD, Text = "LICENSE AND CREDITS", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	addDivider(licenseCard, 14, 34, 292)
	makeLabel({ Parent = licenseCard, Position = UDim2.fromOffset(14, 43), Size = UDim2.fromOffset(292, 14), Font = FONT_BOLD, Text = "Auto Block: Original work by Ayer (@aristooey)", TextColor3 = PAL.AccentSoft, TextSize = 9, ZIndex = 5 })
	makeLabel({ Parent = licenseCard, Position = UDim2.fromOffset(14, 60), Size = UDim2.fromOffset(292, 32), Font = FONT_BODY, Text = "M1AutoBlock is used under the MIT License with Attribution Requirement. Source: gitlab.com/aristooey/open-source", TextColor3 = PAL.Muted, TextSize = 8, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 5 })
	addDivider(licenseCard, 14, 94, 292)
	makeLabel({ Parent = licenseCard, Position = UDim2.fromOffset(14, 100), Size = UDim2.fromOffset(292, 12), Font = FONT_BODY, Text = "SigmaAndSkibidi Fights - new build v" .. SSF.Version, TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })
	makeLabel({ Parent = licenseCard, Position = UDim2.fromOffset(14, 113), Size = UDim2.fromOffset(292, 12), Font = FONT_BODY, Text = "Includes profiles, brain sharing, combos, adaptation, recovery and replay tools.", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })

	local sessionCard: any = makePanel(ctx, page, 24, 380, 640, 130, { radius = 8 })
	makeLabel({ Parent = sessionCard, Position = UDim2.fromOffset(16, 12), Size = UDim2.fromOffset(22, 16), Font = FONT_HEAD, Text = "04", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = sessionCard, Position = UDim2.fromOffset(40, 8), Size = UDim2.fromOffset(260, 22), Font = FONT_HEAD, Text = "SESSION AND DATA", TextColor3 = PAL.Text, TextSize = 17, ZIndex = 5 })
	makeLabel({ Parent = sessionCard, Position = UDim2.fromOffset(400, 15), Size = UDim2.fromOffset(224, 11), Font = FONT_BOLD, Text = "SAVED BRAIN DATA STAYS ON DISK", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(sessionCard, 16, 36, 608)
	makeLabel({ Parent = sessionCard, Position = UDim2.fromOffset(16, 45), Size = UDim2.fromOffset(430, 36), Font = FONT_BODY, Text = "Save writes the learning state to SigmaAndSkibidiFights/brain_v2.json when file access is available. Unload stops every module, releases inputs and removes the GUI.", TextColor3 = PAL.Muted, TextSize = 9, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 5 })
	makeActionButton(ctx, sessionCard, 16, 88, 132, 34, "SAVE BRAIN", "accent", function()
		saveBrainFromGui(ctx)
	end, { fontSize = 9 })
	local unloadButton: any = makeActionButton(ctx, sessionCard, 160, 88, 152, 34, "UNLOAD SCRIPT", "danger", function()
		local now: any = os.clock()
		if now < (ctx.unloadArmedUntil or 0) then
			ctx.unloadArmedUntil = 0
			if type(ctx.api.unload) == "function" then
				local okCall: any = pcall(ctx.api.unload)
				if not okCall then
					notify(ctx, "Unload failed.", PAL.Ember)
				end
			end
		else
			ctx.unloadArmedUntil = now + 2.5
			notify(ctx, "Click UNLOAD SCRIPT again to confirm.", PAL.Ember)
			if ctx.refreshAll then
				ctx.refreshAll()
			end
		end
	end, { fontSize = 10 })
	makeLabel({ Parent = sessionCard, Position = UDim2.fromOffset(336, 96), Size = UDim2.fromOffset(288, 14), Font = FONT_BODY, Text = "Re-running the script replaces this build cleanly.", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addRefresher(ctx, function()
		if os.clock() < (ctx.unloadArmedUntil or 0) then
			unloadButton.setText("CONFIRM UNLOAD")
		else
			unloadButton.setText("UNLOAD SCRIPT")
		end
	end)

	makeLabel({ Parent = page, Position = UDim2.fromOffset(24, 516), Size = UDim2.fromOffset(640, 14), Font = FONT_BODY, Text = "SigmaAndSkibidi Fights v" .. SSF.Version .. "  -  Auto Block: Original work by Ayer (@aristooey)", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5 })
end

local extrasClockText: any

extrasClockText = function(timestamp: any): string
	local n: any = tonumber(timestamp) or 0
	if n <= 0 then
		return "never"
	end
	local ok, text = pcall(function()
		return os.date("%H:%M:%S", n)
	end)
	if ok and type(text) == "string" and text ~= "" then
		return text
	end
	return "saved"
end

local extrasPaintOnOff: any

extrasPaintOnOff = function(label: any, on: boolean)
	label.Text = on and "ON" or "OFF"
	label.TextColor3 = on and PAL.Success or PAL.Muted
end

local refreshExtrasProfile: any

refreshExtrasProfile = function(ctx: any, config: any, refs: any)
	local info: any = extrasRead(ctx, "getConfigInfo")
	if info == nil then
		refs.badge.Text = "OFFLINE"
		refs.badge.TextColor3 = PAL.Dim
		refs.info.Text = "Config info is unavailable in this build."
		return
	end
	local profile: any = tostring(info.profile or "custom")
	if type(config.Extras) ~= "table" then
		config.Extras = {}
	end
	config.Extras.ActiveProfile = profile
	local label: any = info.profileLabel
	if type(label) ~= "string" then
		local okLabel, fromModule = extrasCall(ctx, "profileLabel", profile)
		label = okLabel and type(fromModule) == "string" and fromModule or (profile == "custom" and "CUSTOM" or string.upper(profile))
	end
	refs.badge.Text = string.upper(tostring(label))
	refs.badge.TextColor3 = PAL.AccentSoft
	refs.info.Text = string.format(
		"CONFIG %s | FILE %s | AUTO %s\nPROFILE %s | SAVED %s | %s",
		info.loaded and "LOADED" or "DEFAULT",
		info.available and "READY" or "UNAVAILABLE",
		info.autoPersist and "ON" or "OFF",
		string.upper(label),
		extrasClockText(info.savedAt),
		tostring(info.path or "config_v1.json")
	)
end

local refreshExtrasShare: any

refreshExtrasShare = function(ctx: any, refs: any)
	local share: any = extrasRead(ctx, "getShareInfo")
	if share == nil then
		refs.hint.Text = "Brain sharing module unavailable in this build."
		refs.hint.TextColor3 = PAL.Dim
		refs.info.Text = "SHARE FILE: --"
		return
	end
	local action: any = tostring(share.action or "")
	local message: any = tostring(share.message or "")
	if action ~= "" and message ~= "" then
		refs.hint.Text = "LAST " .. string.upper(action) .. ": " .. message
		refs.hint.TextColor3 = PAL.AccentSoft
	else
		refs.hint.Text = "Export or import brain policies through file or clipboard JSON."
		refs.hint.TextColor3 = PAL.Dim
	end
	refs.info.Text = string.format(
		"SHARE FILE: %s\nLAST ACTION: %s | %s",
		tostring(share.path or "brain_shared_v1.json"),
		action ~= "" and string.upper(action) or "NONE",
		extrasClockText(share.at)
	)
end

local refreshExtrasPractice: any

refreshExtrasPractice = function(ctx: any, refs: any)
	local stats: any = extrasRead(ctx, "getPracticeStats")
	if stats == nil then
		refs.switch.set(false, false)
		refs.state.Text = "N/A"
		refs.state.TextColor3 = PAL.Dim
		refs.badge.Text = "UNAVAILABLE"
		refs.badge.TextColor3 = PAL.Dim
		refs.target.Text = "TARGET  --"
		refs.info.Text = "Combo practice module unavailable in this build."
		return
	end
	local enabled: any = stats.enabled == true
	refs.switch.set(enabled, false)
	extrasPaintOnOff(refs.state, enabled)
	extrasPaintOnOff(refs.badge, enabled)
	refs.target.Text = string.format("TARGET  %s  (%d)", string.upper(tostring(stats.label or stats.targetId or "--")), math.floor(tonumber(stats.targetCount) or 0))
	local rate: any = tonumber(stats.rate) or 0
	local last: any = string.upper(tostring(stats.lastResult or "idle"))
	local dealt: any = tonumber(stats.lastDealt) or 0
	if dealt > 0 then
		last = last .. " " .. formatCount(dealt)
	end
	refs.info.Text = string.format(
		"REPS %d | LANDED %d | RATE %s | LAST %s",
		math.floor(tonumber(stats.reps) or 0),
		math.floor(tonumber(stats.landed) or 0),
		formatPct(rate),
		last
	)
end

local refreshExtrasAdapt: any

refreshExtrasAdapt = function(ctx: any, refs: any)
	local stats: any = extrasRead(ctx, "getAdaptStats")
	if stats == nil then
		refs.switch.set(false, false)
		refs.state.Text = "N/A"
		refs.state.TextColor3 = PAL.Dim
		refs.badge.Text = "UNAVAILABLE"
		refs.badge.TextColor3 = PAL.Dim
		refs.strength.Text = "STRENGTH --"
		refs.line1.Text = "Adaptation module unavailable in this build."
		refs.line2.Text = ""
		return
	end
	local enabled: any = stats.enabled == true
	local tracked: any = math.floor(tonumber(stats.tracked) or 0)
	local samples: any = math.floor(tonumber(stats.samples) or 0)
	refs.switch.set(enabled, false)
	extrasPaintOnOff(refs.state, enabled)
	refs.badge.Text = string.format("%d PROFILES", tracked)
	refs.badge.TextColor3 = tracked > 0 and PAL.AccentSoft or PAL.Dim
	refs.strength.Text = string.format("STRENGTH %s", formatPct(tonumber(stats.strength) or 0.18))
	refs.line1.Text = string.format("TRACKED %d | SAMPLES %d | TAG %s", tracked, samples, string.upper(tostring(stats.currentTag or "neutral")))
	local currentName: any = tostring(stats.currentName or "none")
	refs.line2.Text = "NAME " .. truncate(string.upper(currentName), 24)
	refs.line2.TextColor3 = currentName ~= "none" and PAL.Text or PAL.Dim
end

local refreshExtrasRecover: any

refreshExtrasRecover = function(ctx: any, refs: any)
	local stats: any = extrasRead(ctx, "getRecoveryStats")
	if stats == nil then
		refs.autoSwitch.set(false, false)
		refs.rejoinSwitch.set(false, false)
		refs.wakeSwitch.set(false, false)
		extrasPaintOnOff(refs.autoState, false)
		extrasPaintOnOff(refs.rejoinState, false)
		extrasPaintOnOff(refs.wakeState, false)
		refs.badge.Text = "UNAVAILABLE"
		refs.badge.TextColor3 = PAL.Dim
		refs.info.Text = "Recovery module unavailable in this build."
		return
	end
	local autoRecover: any = stats.autoRecover == true
	local rejoin: any = stats.rejoin == true
	local autoWake: any = stats.autoWake == true
	refs.autoSwitch.set(autoRecover, false)
	refs.rejoinSwitch.set(rejoin, false)
	refs.wakeSwitch.set(autoWake, false)
	extrasPaintOnOff(refs.autoState, autoRecover)
	extrasPaintOnOff(refs.rejoinState, rejoin)
	extrasPaintOnOff(refs.wakeState, autoWake)
	local status: any = string.upper(tostring(stats.status or "idle"))
	refs.badge.Text = status
	refs.badge.TextColor3 = status == "IDLE" and PAL.Dim or PAL.AccentSoft
	refs.info.Text = string.format(
		"DEATHS %d | RECOVERIES %d | WAKES %d\nREJOIN ATTEMPTS %d | DELAY %.1fs | WAKE %.2fs",
		math.floor(tonumber(stats.deaths) or 0),
		math.floor(tonumber(stats.recoveries) or 0),
		math.floor(tonumber(stats.wakes) or 0),
		math.floor(tonumber(stats.rejoinAttempts) or 0),
		tonumber(stats.recoverDelay) or 2.5,
		tonumber(stats.wakeInterval) or 0.55
	)
end

local refreshExtrasReplay: any

refreshExtrasReplay = function(ctx: any, config: any, refs: any)
	local recStats: any = {}
	local api: any = ctx.api
	if api and api.recorder and type(api.recorder.getStats) == "function" then
		local okRec, result = pcall(api.recorder.getStats)
		if okRec and type(result) == "table" then
			recStats = result
		end
	end
	local recorderOn: any = config.Recorder ~= nil and config.Recorder.Enabled == true
	local recordingNow: any = recStats.recording == true
	local state: any = recorderOn and (recordingNow and "REC" or "PAUSED") or "OFF"
	refs.badge.Text = state
	refs.badge.TextColor3 = recorderOn and (recordingNow and PAL.Success or PAL.AccentSoft) or PAL.Muted
	local exportInfo: any = extrasRead(ctx, "getExportInfo")
	local lastAction: any = "NONE"
	local lastMessage: any = ""
	local replayPath: any = "replay_v1.json"
	if exportInfo then
		lastAction = string.upper(tostring(exportInfo.action or "none"))
		lastMessage = tostring(exportInfo.message or "")
		replayPath = tostring(exportInfo.replayPath or replayPath)
	end
	refs.info.Text = string.format(
		"EVENTS %d | PATTERNS %d | SAMPLES %d | TIMINGS %d\nLAST %s | REPLAY %s",
		math.floor(tonumber(recStats.events) or 0),
		math.floor(tonumber(recStats.patterns) or 0),
		math.floor(tonumber(recStats.samples) or 0),
		math.floor(tonumber(recStats.timings) or 0),
		lastAction,
		replayPath
	)
	refs.hint.Text = lastMessage ~= "" and truncate(lastMessage, 70) or "Export replays and telemetry to file or clipboard JSON."
end

local refreshExtrasKeybinds: any

refreshExtrasKeybinds = function(ctx: any, config: any, refs: any)
	local report: any = extrasKeybindReport(ctx)
	if report == nil then
		refs.summary.Text = "KEYBIND REPORT UNAVAILABLE"
		refs.summary.TextColor3 = PAL.Dim
		refs.body.Text = "Keybind conflict tools are unavailable in this build."
		refs.body.TextColor3 = PAL.Dim
		refs.tip.Text = "GUARD --"
		return
	end
	local valid: any = report.valid == true
	local conflicts: any = type(report.conflicts) == "table" and #report.conflicts or 0
	local invalid: any = type(report.invalid) == "table" and #report.invalid or 0
	local summary: any = tostring(report.summary or (valid and "Keybinds clear." or "Keybind conflict detected."))
	refs.summary.Text = truncate(string.upper(summary), 84)
	refs.summary.TextColor3 = valid and PAL.Success or PAL.AccentSoft
	refs.body.TextColor3 = valid and PAL.Dim or PAL.AccentSoft
	local bindings: any = type(report.bindings) == "table" and report.bindings or {}
	local keys: any = config.Keys or {}
	refs.body.Text = string.format(
		"VALID %s | CONFLICTS %d | INVALID %d\nTOGGLE %s | GUI %s | AUTO BLOCK %s",
		valid and "YES" or "NO",
		conflicts,
		invalid,
		keyLabel(bindings.Toggle or keys.Toggle),
		keyLabel(bindings.Gui or keys.Gui),
		keyLabel(bindings.AutoBlock or keys.AutoBlock)
	)
	local guardOn: any = type(config.Extras) == "table" and config.Extras.KeybindGuard ~= false
	refs.tip.Text = guardOn and "GUARD ACTIVE" or "GUARD OFF"
	refs.tip.TextColor3 = guardOn and PAL.Success or PAL.Dim
end

local makeExtrasCard: any

makeExtrasCard = function(ctx: any, page: Instance, x: number, y: number, w: number, h: number, index: string, title: string, tinted: boolean?): any
	local card: any = makePanel(ctx, page, x, y, w, h, { radius = 8, tinted = tinted == true })
	local left: any = 12
	if tinted == true then
		addRail(card, h)
		left = 14
	end
	makeLabel({ Parent = card, Position = UDim2.fromOffset(left, 8), Size = UDim2.fromOffset(22, 16), Font = FONT_HEAD, Text = index, TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = card, Position = UDim2.fromOffset(left + 22, 6), Size = UDim2.fromOffset(w - left - 110, 20), Font = FONT_HEAD, Text = title, TextColor3 = PAL.Text, TextSize = 15, ZIndex = 5 })
	addDivider(card, left, 28, w - left * 2)
	return card
end

local makeExtrasBadge: any

makeExtrasBadge = function(card: any, w: number, text: string, color: Color3?): any
	return makeLabel({ Parent = card, Position = UDim2.fromOffset(w - 118, 11), Size = UDim2.fromOffset(104, 11), Font = FONT_BOLD, Text = text, TextColor3 = color or PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
end

local buildExtrasProfile: any

buildExtrasProfile = function(ctx: any, page: any)
	local config: any = ctx.config
	local card: any = makeExtrasCard(ctx, page, 24, 78, 314, 128, "01", "PROFILE & CONFIG", true)
	local badge: any = makeExtrasBadge(card, 314, "CUSTOM")
	local profiles: any = extrasRead(ctx, "getProfiles")
	local presets: any = {}
	if type(profiles) == "table" then
		for index = 1, math.min(#profiles, 5) do
			local item: any = profiles[index]
			if type(item) == "table" and type(item.id) == "string" then
				presets[#presets + 1] = { id = item.id, label = tostring(item.label or item.id) }
			end
		end
	end
	if #presets == 0 then
		presets = {
			{ id = "balanced", label = "BALANCED" },
			{ id = "rush", label = "RUSH" },
			{ id = "turtle", label = "TURTLE" },
			{ id = "techlab", label = "TECH LAB" },
			{ id = "chaos", label = "CHAOS" },
		}
	end
	for index, item in ipairs(presets) do
		local id: string = item.id
		local label: string = item.label
		makeChoiceChip(ctx, card, 14 + (index - 1) * 48, 36, 45, 20, label, function(): boolean
			return type(config.Extras) == "table" and config.Extras.ActiveProfile == id
		end, function()
			extrasApplyProfile(ctx, id, label)
		end, 8)
	end
	makeChoiceChip(ctx, card, 254, 36, 45, 20, "CUSTOM", function(): boolean
		return type(config.Extras) ~= "table" or config.Extras.ActiveProfile == nil or config.Extras.ActiveProfile == "custom"
	end, function()
		notify(ctx, "CUSTOM profile edits stay live in this panel.", PAL.AccentSoft)
		if ctx.refreshAll then
			ctx.refreshAll()
		end
	end, 8)
	makeActionButton(ctx, card, 14, 62, 138, 24, "SAVE CONFIG", "accent", function()
		extrasSaveConfig(ctx)
	end, { fontSize = 8, radius = 5 })
	makeActionButton(ctx, card, 160, 62, 140, 24, "RESET CONFIG", "danger", function()
		extrasResetConfig(ctx)
	end, { fontSize = 8, radius = 5 })
	local info: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(14, 90), Size = UDim2.fromOffset(286, 34), Font = FONT_BODY, Text = "", TextColor3 = PAL.Dim, TextSize = 8, TextWrapped = true, ZIndex = 5 })
	local refs: any = { badge = badge, info = info }
	addRefresher(ctx, function()
		refreshExtrasProfile(ctx, config, refs)
	end)
end

local buildExtrasSharing: any

buildExtrasSharing = function(ctx: any, page: any)
	local card: any = makeExtrasCard(ctx, page, 350, 78, 314, 128, "02", "BRAIN SHARING", false)
	makeExtrasBadge(card, 314, "FILE + CLIPBOARD")
	local hint: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(14, 34), Size = UDim2.fromOffset(286, 26), Font = FONT_BODY, Text = "", TextColor3 = PAL.Dim, TextSize = 8, TextWrapped = true, ZIndex = 5 })
	makeActionButton(ctx, card, 14, 64, 74, 24, "EXPORT", "accent", function()
		extrasInvoke(ctx, "exportBrain", "Brain export")
	end, { fontSize = 8, radius = 5 })
	makeActionButton(ctx, card, 94, 64, 100, 24, "IMPORT MERGE", "default", function()
		extrasInvoke(ctx, "importBrain", "Brain import", "merge")
	end, { fontSize = 8, radius = 5 })
	makeActionButton(ctx, card, 200, 64, 100, 24, "IMPORT REPLACE", "danger", function()
		extrasInvoke(ctx, "importBrain", "Brain import", "replace")
	end, { fontSize = 8, radius = 5 })
	local info: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(14, 93), Size = UDim2.fromOffset(286, 30), Font = FONT_BODY, Text = "", TextColor3 = PAL.Dim, TextSize = 8, TextWrapped = true, ZIndex = 5 })
	local refs: any = { hint = hint, info = info }
	addRefresher(ctx, function()
		refreshExtrasShare(ctx, refs)
	end)
end

local buildExtrasPractice: any

buildExtrasPractice = function(ctx: any, page: any)
	local config: any = ctx.config
	local card: any = makeExtrasCard(ctx, page, 24, 214, 314, 108, "03", "COMBO PRACTICE", true)
	local badge: any = makeExtrasBadge(card, 314, "OFF")
	local sw: any = makeSwitch(ctx, card, 14, 38, {
		w = 44,
		h = 22,
		knob = 16,
		offX = 3,
		onX = 25,
		on = type(config.Extras) == "table" and config.Extras.ComboPractice == true,
		onChanged = function(on: boolean)
			local okCall, result = extrasCall(ctx, "setPracticeEnabled", on)
			if not okCall then
				extrasFinish(ctx, false, "Combo practice is unavailable in this build.", PAL.Ember)
				return
			end
			extrasSyncFlag(config, "ComboPractice", result)
			extrasFinish(ctx, result == true, result == true and "Combo practice ON." or "Combo practice OFF.", result == true and PAL.Success or PAL.Muted)
		end,
	})
	local state: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(64, 44), Size = UDim2.fromOffset(34, 12), Font = FONT_BOLD, Text = "OFF", TextColor3 = PAL.Muted, TextSize = 8, ZIndex = 5 })
	local target: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(100, 40), Size = UDim2.fromOffset(200, 18), Font = FONT_HEAD, Text = "TARGET  --", TextColor3 = PAL.AccentSoft, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	makeActionButton(ctx, card, 14, 64, 138, 22, "CYCLE TARGET", "default", function()
		local okCall, nextId = extrasCall(ctx, "cyclePracticeTarget")
		if not okCall then
			extrasFinish(ctx, false, "Practice targets are unavailable in this build.", PAL.Ember)
			return
		end
		extrasFinish(ctx, true, "Practice target: " .. tostring(nextId or "--") .. ".", PAL.AccentSoft)
	end, { fontSize = 8, radius = 5 })
	makeActionButton(ctx, card, 160, 64, 140, 22, "RESET PRACTICE", "danger", function()
		extrasInvoke(ctx, "resetPractice", "Practice reset")
	end, { fontSize = 8, radius = 5 })
	local info: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(14, 90), Size = UDim2.fromOffset(286, 14), Font = FONT_BOLD, Text = "", TextColor3 = PAL.Muted, TextSize = 8, ZIndex = 5 })
	local refs: any = { switch = sw, state = state, badge = badge, target = target, info = info }
	addRefresher(ctx, function()
		refreshExtrasPractice(ctx, refs)
	end)
end

local buildExtrasAdaptation: any

buildExtrasAdaptation = function(ctx: any, page: any)
	local config: any = ctx.config
	local card: any = makeExtrasCard(ctx, page, 350, 214, 314, 108, "04", "OPPONENT ADAPTATION", false)
	local badge: any = makeExtrasBadge(card, 314, "0 PROFILES")
	local sw: any = makeSwitch(ctx, card, 14, 38, {
		w = 44,
		h = 22,
		knob = 16,
		offX = 3,
		onX = 25,
		on = type(config.Extras) == "table" and config.Extras.OpponentAdaptation == true,
		onChanged = function(on: boolean)
			local okCall, result = extrasCall(ctx, "setAdaptationEnabled", on)
			if not okCall then
				extrasFinish(ctx, false, "Opponent adaptation is unavailable in this build.", PAL.Ember)
				return
			end
			extrasSyncFlag(config, "OpponentAdaptation", result)
			extrasFinish(ctx, result == true, result == true and "Opponent adaptation ON." or "Opponent adaptation OFF.", result == true and PAL.Success or PAL.Muted)
		end,
	})
	local state: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(64, 44), Size = UDim2.fromOffset(34, 12), Font = FONT_BOLD, Text = "OFF", TextColor3 = PAL.Muted, TextSize = 8, ZIndex = 5 })
	local strength: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(100, 40), Size = UDim2.fromOffset(200, 18), Font = FONT_HEAD, Text = "STRENGTH 18%", TextColor3 = PAL.AccentSoft, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local line1: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(14, 64), Size = UDim2.fromOffset(286, 12), Font = FONT_BOLD, Text = "", TextColor3 = PAL.Muted, TextSize = 8, ZIndex = 5 })
	local line2: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(14, 80), Size = UDim2.fromOffset(200, 14), Font = FONT_BOLD, Text = "", TextColor3 = PAL.Text, TextSize = 8, ZIndex = 5 })
	makeActionButton(ctx, card, 222, 76, 80, 22, "RESET", "danger", function()
		extrasInvoke(ctx, "resetAdaptation", "Adaptation reset")
	end, { fontSize = 8, radius = 5 })
	local refs: any = { badge = badge, switch = sw, state = state, strength = strength, line1 = line1, line2 = line2 }
	addRefresher(ctx, function()
		refreshExtrasAdapt(ctx, refs)
	end)
end

local buildExtrasRecover: any

buildExtrasRecover = function(ctx: any, page: any)
	local config: any = ctx.config
	local extrasCfg: any = type(config.Extras) == "table" and config.Extras or {}
	local card: any = makeExtrasCard(ctx, page, 24, 330, 314, 108, "05", "RECOVER & WAKE", true)
	local badge: any = makeExtrasBadge(card, 314, "IDLE")

	makeLabel({ Parent = card, Position = UDim2.fromOffset(14, 33), Size = UDim2.fromOffset(90, 11), Font = FONT_BOLD, Text = "AUTO RECOVER", TextColor3 = PAL.Dim, TextSize = 7, ZIndex = 5 })
	local autoSwitch: any = makeSwitch(ctx, card, 14, 46, {
		w = 44,
		h = 22,
		knob = 16,
		offX = 3,
		onX = 25,
		on = extrasCfg.AutoRecover == true,
		onChanged = function(on: boolean)
			local okCall, result = extrasCall(ctx, "setAutoRecover", on)
			if not okCall then
				extrasFinish(ctx, false, "Auto recover is unavailable in this build.", PAL.Ember)
				return
			end
			extrasSyncFlag(config, "AutoRecover", result)
			extrasFinish(ctx, result == true, result == true and "Auto recover ON." or "Auto recover OFF.", result == true and PAL.Success or PAL.Muted)
		end,
	})
	local autoState: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(64, 51), Size = UDim2.fromOffset(36, 12), Font = FONT_BOLD, Text = extrasCfg.AutoRecover == true and "ON" or "OFF", TextColor3 = extrasCfg.AutoRecover == true and PAL.Success or PAL.Muted, TextSize = 8, ZIndex = 5 })

	makeLabel({ Parent = card, Position = UDim2.fromOffset(112, 33), Size = UDim2.fromOffset(90, 11), Font = FONT_BOLD, Text = "REJOIN", TextColor3 = PAL.Dim, TextSize = 7, ZIndex = 5 })
	local rejoinSwitch: any = makeSwitch(ctx, card, 112, 46, {
		w = 44,
		h = 22,
		knob = 16,
		offX = 3,
		onX = 25,
		on = extrasCfg.RecoverRejoin == true,
		onChanged = function(on: boolean)
			local okCall, result = extrasCall(ctx, "setRecoverRejoin", on)
			if not okCall then
				extrasFinish(ctx, false, "Rejoin is unavailable in this build.", PAL.Ember)
				return
			end
			extrasSyncFlag(config, "RecoverRejoin", result)
			extrasFinish(ctx, result == true, result == true and "Rejoin ON." or "Rejoin OFF.", result == true and PAL.Success or PAL.Muted)
		end,
	})
	local rejoinState: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(162, 51), Size = UDim2.fromOffset(36, 12), Font = FONT_BOLD, Text = extrasCfg.RecoverRejoin == true and "ON" or "OFF", TextColor3 = extrasCfg.RecoverRejoin == true and PAL.Success or PAL.Muted, TextSize = 8, ZIndex = 5 })

	makeLabel({ Parent = card, Position = UDim2.fromOffset(210, 33), Size = UDim2.fromOffset(90, 11), Font = FONT_BOLD, Text = "AUTO WAKE", TextColor3 = PAL.Dim, TextSize = 7, ZIndex = 5 })
	local wakeSwitch: any = makeSwitch(ctx, card, 210, 46, {
		w = 44,
		h = 22,
		knob = 16,
		offX = 3,
		onX = 25,
		on = extrasCfg.AutoWake == true,
		onChanged = function(on: boolean)
			local okCall, result = extrasCall(ctx, "setAutoWake", on)
			if not okCall then
				extrasFinish(ctx, false, "Auto wake is unavailable in this build.", PAL.Ember)
				return
			end
			extrasSyncFlag(config, "AutoWake", result)
			extrasFinish(ctx, result == true, result == true and "Auto wake ON." or "Auto wake OFF.", result == true and PAL.Success or PAL.Muted)
		end,
	})
	local wakeState: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(260, 51), Size = UDim2.fromOffset(36, 12), Font = FONT_BOLD, Text = extrasCfg.AutoWake == true and "ON" or "OFF", TextColor3 = extrasCfg.AutoWake == true and PAL.Success or PAL.Muted, TextSize = 8, ZIndex = 5 })

	makeActionButton(ctx, card, 14, 78, 102, 22, "WAKE NOW", "accent", function()
		local okCall, woke = extrasCall(ctx, "wakeNow")
		if not okCall then
			extrasFinish(ctx, false, "Wake input is unavailable in this build.", PAL.Ember)
			return
		end
		local ok: any = woke == true
		extrasFinish(ctx, ok, ok and "Wake input sent." or "Wake input could not be sent.", ok and PAL.Success or PAL.Ember)
	end, { fontSize = 8, radius = 5 })
	local info: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(124, 73), Size = UDim2.fromOffset(176, 28), Font = FONT_BOLD, Text = "", TextColor3 = PAL.Muted, TextSize = 7, TextWrapped = true, ZIndex = 5 })
	local refs: any = {
		badge = badge,
		autoSwitch = autoSwitch,
		rejoinSwitch = rejoinSwitch,
		wakeSwitch = wakeSwitch,
		autoState = autoState,
		rejoinState = rejoinState,
		wakeState = wakeState,
		info = info,
	}
	addRefresher(ctx, function()
		refreshExtrasRecover(ctx, refs)
	end)
end

local buildExtrasReplay: any

buildExtrasReplay = function(ctx: any, page: any)
	local config: any = ctx.config
	local card: any = makeExtrasCard(ctx, page, 350, 330, 314, 108, "06", "REPLAY & TELEMETRY", false)
	local badge: any = makeExtrasBadge(card, 314, "OFF")
	makeActionButton(ctx, card, 14, 36, 88, 23, "EXPORT REPLAY", "accent", function()
		extrasInvoke(ctx, "exportReplay", "Replay export")
	end, { fontSize = 7, radius = 5 })
	makeActionButton(ctx, card, 108, 36, 90, 23, "IMPORT REPLAY", "default", function()
		extrasInvoke(ctx, "importReplay", "Replay import")
	end, { fontSize = 7, radius = 5 })
	makeActionButton(ctx, card, 204, 36, 96, 23, "EXPORT TELEMETRY", "accent", function()
		extrasInvoke(ctx, "exportTelemetry", "Telemetry export")
	end, { fontSize = 7, radius = 5 })
	local info: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(14, 63), Size = UDim2.fromOffset(286, 26), Font = FONT_BOLD, Text = "", TextColor3 = PAL.Muted, TextSize = 8, TextWrapped = true, ZIndex = 5 })
	local hint: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(14, 92), Size = UDim2.fromOffset(286, 12), Font = FONT_BODY, Text = "", TextColor3 = PAL.Dim, TextSize = 8, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 })
	local refs: any = { badge = badge, info = info, hint = hint }
	addRefresher(ctx, function()
		refreshExtrasReplay(ctx, config, refs)
	end)
end

local buildExtrasKeybinds: any

buildExtrasKeybinds = function(ctx: any, page: any)
	local config: any = ctx.config
	local card: any = makeExtrasCard(ctx, page, 24, 446, 640, 88, "07", "KEYBIND CONFLICT", true)
	local summary: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(250, 11), Size = UDim2.fromOffset(374, 12), Font = FONT_BOLD, Text = "KEYBINDS CLEAR", TextColor3 = PAL.Success, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local body: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(16, 38), Size = UDim2.fromOffset(440, 38), Font = FONT_BOLD, Text = "", TextColor3 = PAL.Dim, TextSize = 8, TextWrapped = true, ZIndex = 5 })
	makeActionButton(ctx, card, 472, 30, 152, 32, "FIX CONFLICTS", "accent", function()
		local okCall, count, message = extrasCall(ctx, "fixKeybindConflicts")
		if not okCall then
			extrasFinish(ctx, false, "Keybind fixer is unavailable in this build.", PAL.Ember)
			return
		end
		local fixed: any = tonumber(count) or 0
		local text: any = type(message) == "string" and message or (fixed > 0 and "Keybind conflicts fixed." or "Keybinds already clear.")
		extrasFinish(ctx, fixed > 0, text, fixed > 0 and PAL.Success or PAL.Dim)
	end, { fontSize = 9, radius = 6 })
	local tip: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(472, 66), Size = UDim2.fromOffset(152, 10), Font = FONT_BOLD, Text = "GUARD ACTIVE", TextColor3 = PAL.Success, TextSize = 7, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local refs: any = { summary = summary, body = body, tip = tip }
	addRefresher(ctx, function()
		refreshExtrasKeybinds(ctx, config, refs)
	end)
end

local buildExtras: any

buildExtras = function(ctx: any, page: any)
	pageHeader(ctx, page, "05", "EXTRAS", "TOOLS AND WATCHERS", "extras")
	buildExtrasProfile(ctx, page)
	buildExtrasSharing(ctx, page)
	buildExtrasPractice(ctx, page)
	buildExtrasAdaptation(ctx, page)
	buildExtrasRecover(ctx, page)
	buildExtrasReplay(ctx, page)
	buildExtrasKeybinds(ctx, page)
end

local makeNav: any

makeNav = function(ctx: any, sidebar: Instance, def: any, y: number): any
	local active: any = false
	local hover: any = false
	local button: any = makeButton({
		Parent = sidebar,
		Position = UDim2.fromOffset(14, y),
		Size = UDim2.fromOffset(204, 38),
		BackgroundColor3 = PAL.SurfaceHi,
		BackgroundTransparency = 1,
		ZIndex = 5,
	})
	rounded(button, 8)
	local buttonStroke: any = stroke(button, PAL.Stroke, 1, 1)
	local icon: any = new("Frame", {
		Name = "Icon",
		Active = false,
		BackgroundColor3 = PAL.SurfaceHi,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 6),
		Size = UDim2.fromOffset(26, 26),
		ZIndex = 6,
	}, button)
	rounded(icon, 6)
	local iconStroke: any = stroke(icon, PAL.StrokeSoft, 1)
	local vector: any = makeVectorIcon(icon, 18, def.id, 7, PAL.Muted)
	vector.root.Position = UDim2.fromOffset(4, 4)
	local label: any = makeLabel({
		Parent = button,
		Position = UDim2.fromOffset(48, 3),
		Size = UDim2.fromOffset(122, 18),
		Font = FONT_HEAD,
		Text = def.label,
		TextColor3 = PAL.Muted,
		TextSize = 14,
		ZIndex = 6,
	})
	local subLabel: any = makeLabel({
		Parent = button,
		Position = UDim2.fromOffset(49, 20),
		Size = UDim2.fromOffset(122, 10),
		Font = FONT_BOLD,
		Text = def.sub,
		TextColor3 = PAL.Dim,
		TextSize = 7,
		ZIndex = 6,
	})
	local indexLabel: any = makeLabel({
		Parent = button,
		Position = UDim2.fromOffset(174, 13),
		Size = UDim2.fromOffset(18, 12),
		Font = FONT_HEAD,
		Text = def.index,
		TextColor3 = PAL.Dim,
		TextSize = 9,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 6,
	})
	attachPress(ctx, button)

	local apply: any

	apply = function()
		local bg: any = PAL.SurfaceHi
		local bgT: any = 1
		local stC: any = PAL.Stroke
		local stT: any = 1
		local ibg: any = PAL.SurfaceHi
		local istC: any = PAL.StrokeSoft
		local iTxt: any = PAL.Muted
		local lTxt: any = PAL.Muted
		local sTxt: any = PAL.Dim
		local nTxt: any = PAL.Dim
		if active then
			bg = Color3.fromRGB(62, 18, 28)
			bgT = 0
			stC = PAL.Accent
			stT = 0
			ibg = PAL.AccentTint
			istC = PAL.AccentDeep
			iTxt = PAL.AccentSoft
			lTxt = PAL.Text
			sTxt = PAL.AccentSoft
			nTxt = PAL.AccentSoft
		elseif hover then
			bg = PAL.SurfaceHi
			bgT = 0.25
			stC = PAL.Stroke
			stT = 0.4
			ibg = PAL.SurfaceHi
			istC = PAL.Stroke
			iTxt = PAL.AccentSoft
			lTxt = PAL.Text
		end
		TweenService:Create(button, TWEEN_NAV, { BackgroundColor3 = bg, BackgroundTransparency = bgT }):Play()
		TweenService:Create(buttonStroke, TWEEN_NAV, { Color = stC, Transparency = stT }):Play()
		TweenService:Create(icon, TWEEN_NAV, { BackgroundColor3 = ibg }):Play()
		TweenService:Create(iconStroke, TWEEN_NAV, { Color = istC }):Play()
		vector.setColor(iTxt)
		label.TextColor3 = lTxt
		subLabel.TextColor3 = sTxt
		indexLabel.TextColor3 = nTxt
	end

	track(ctx, button.MouseEnter, function()
		hover = true
		if not active then
			apply()
		end
	end)
	track(ctx, button.MouseLeave, function()
		hover = false
		if not active then
			apply()
		end
	end)
	track(ctx, button.Activated, function()
		if ctx.showPage then
			ctx.showPage(def.id)
		end
	end)
	apply()

	return {
		id = def.id,
		button = button,
		setActive = function(value: boolean)
			local nextActive: any = value == true
			if nextActive == active then
				return
			end
			active = nextActive
			hover = false
			apply()
		end,
	}
end

local updateHud: any

updateHud = function(ctx: any)
	local hudGui: any = ctx.hudGui
	if not hudGui then
		return
	end
	local hudOn: any = ctx.options.hud == true
	hudGui.Enabled = hudOn
	if not hudOn then
		return
	end
	local config: any = ctx.config
	local fightOn: any = config.Fights.Enabled == true
	local blockOn: any = config.AutoBlock.Enabled == true
	local trainingOn: any = config.Brain.Training == true
	local status: any = "STANDBY"
	if fightOn then
		status = trainingOn and "TRAINING" or "ARMED"
	elseif blockOn then
		status = "BLOCK ONLY"
	end
	local ms: any = pingMilliseconds()
	local pingStr: any = pingText(ms)
	if ctx.hudLabel then
		ctx.hudLabel.Text = string.format("<font color=\"#ff3b4b\">*</font>  %s  <font color=\"#ff8288\">|  %s</font>", status, pingStr)
	end
	if ctx.hudShadow then
		ctx.hudShadow.Text = "*  " .. status .. "  |  " .. pingStr
	end
end

local buildHud: any

buildHud = function(ctx: any)
	local hudGui: any = new("ScreenGui", {
		Name = "SigmaAndSkibidiFightsHud",
		DisplayOrder = 1000000,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Enabled = false,
	}, PlayerGui)
	ctx.hudGui = hudGui
	ctx.hudShadow = new("TextLabel", {
		Name = "HudShadow",
		AnchorPoint = Vector2.new(0.5, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Font = FONT_BOLD,
		Position = UDim2.new(0.5, 0, 0, 41),
		Size = UDim2.new(0, 0, 0, 28),
		Text = "",
		TextColor3 = Color3.fromRGB(0, 0, 0),
		TextSize = 11,
		TextTransparency = 0.45,
		ZIndex = 1,
	}, hudGui)
	local pill: any = new("Frame", {
		Name = "HudPill",
		Active = false,
		AnchorPoint = Vector2.new(0.5, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Position = UDim2.new(0.5, 0, 0, 40),
		Size = UDim2.new(0, 0, 0, 28),
		ZIndex = 2,
	}, hudGui)
	rounded(pill, 6)
	local pillStroke: any = stroke(pill, Color3.fromRGB(78, 20, 30), 1)
	paintGradient(pill, Color3.fromRGB(26, 29, 38), PAL.BaseDeep, 90)
	padding(pill, 12, 12, 0, 0)
	new("Frame", {
		Name = "Gloss",
		Active = false,
		BackgroundColor3 = PAL.White,
		BackgroundTransparency = 0.85,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 1, 0, 0),
		Size = UDim2.new(1, -2, 0, 1),
		ZIndex = 5,
	}, pill)
	local label: any = new("TextLabel", {
		Name = "HudLabel",
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Font = FONT_BOLD,
		Position = UDim2.new(0, 0, 0, 0),
		RichText = true,
		Size = UDim2.new(0, 0, 1, 0),
		Text = "",
		TextColor3 = PAL.Text,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 4,
	}, pill)
	ctx.hudLabel = label
	ctx.hudPill = pill
	ctx.hudPillStroke = pillStroke
end

local GRID_DOTS_B64: any = "iVBORw0KGgoAAAANSUhEUgAAABgAAAAYCAYAAADgdz34AAAASUlEQVR42mNgGAWjYBQMLvD//3+m////M5Gih5EEwzkYGBjkodyHjIyMP6jtcvX///+vh2J1Yn3CROtgHRxBREkkj4JRMAroAAAWjCmfvL7IXwAAAABJRU5ErkJggg=="
local B64_CHARS: any = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local b64Values: any = {}
for index = 1, #B64_CHARS do
	b64Values[string.byte(B64_CHARS, index)] = index - 1
end

local decodeBase64: any

decodeBase64 = function(data: any): string
	local pieces: any = {}
	local count: any = 0
	local accumulator: any = 0
	local bits: any = 0
	for index = 1, #data do
		local code: any = string.byte(data, index)
		if code == 61 then
			break
		end
		local value: any = b64Values[code]
		if value then
			accumulator = accumulator * 64 + value
			bits = bits + 6
			while bits >= 8 do
				bits = bits - 8
				local divisor: any = 2 ^ bits
				count = count + 1
				pieces[count] = string.char(math.floor(accumulator / divisor) % 256)
				accumulator = accumulator % divisor
			end
		end
	end
	return table.concat(pieces)
end

local loadEmbeddedAsset: any

loadEmbeddedAsset = function(key: any, filename: any, encoded: any): any
	if type(encoded) ~= "string" or #encoded == 0 then
		return nil
	end
	local cache: any = getgenv().sigmaandskibidi_assets
	if type(cache) ~= "table" then
		cache = {}
		getgenv().sigmaandskibidi_assets = cache
	end
	if type(cache[key]) == "string" and #cache[key] > 0 then
		return cache[key]
	end
	if type(writefile) ~= "function" or type(getcustomasset) ~= "function" then
		return nil
	end
	local exists: any = false
	if type(isfile) == "function" then
		local ok, result = pcall(function()
			return isfile(filename)
		end)
		exists = ok and result == true
	end
	if not exists then
		local decoded: any = decodeBase64(encoded)
		if #decoded == 0 then
			return nil
		end
		local ok: any = pcall(function()
			writefile(filename, decoded)
		end)
		if not ok then
			return nil
		end
	end
	local ok, uri = pcall(function()
		return getcustomasset(filename)
	end)
	if ok and type(uri) == "string" and #uri > 0 then
		cache[key] = uri
		return uri
	end
	return nil
end

local BG_BOLT_CHAINS: any = {
	{ startX = -18, startY = 72, stepX = 46, stepY = 52, segments = 9, red = true },
	{ startX = 704, startY = 40, stepX = -44, stepY = 49, segments = 9, red = false },
	{ startX = 64, startY = 560, stepX = 58, stepY = -54, segments = 8, red = false },
}

local buildBolt: any

buildBolt = function(root: Instance, chain: any): any
	local points: any = {}
	local joints: any = {}
	for step = 0, chain.segments do
		local jx: any = chain.startX + chain.stepX * step
		local jy: any = chain.startY + chain.stepY * step
		local zig: any = 0
		if step > 0 and step < chain.segments then
			zig = (step % 2 == 0) and -13 or 13
		end
		local point: any = Vector2.new(jx + zig, jy + zig * 0.55)
		points[#points + 1] = point
		local joint: any = new("Frame", {
			Name = "BoltJoint",
			Active = false,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = chain.red and PAL.AccentSoft or PAL.White,
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(point.X, point.Y),
			Size = UDim2.fromOffset(4, 4),
			ZIndex = 2,
		}, root)
		rounded(joint, 2)
		joints[#joints + 1] = joint
	end
	local segments: any = {}
	local halos: any = {}
	for step = 1, #points - 1 do
		local a: any = points[step]
		local b: any = points[step + 1]
		local dx: any = b.X - a.X
		local dy: any = b.Y - a.Y
		local length: any = math.sqrt(dx * dx + dy * dy)
		local rotation: any = math.atan2(dy, dx) * 180 / math.pi
		local cx: any = (a.X + b.X) * 0.5
		local cy: any = (a.Y + b.Y) * 0.5
		local halo: any = new("Frame", {
			Name = "BoltHalo",
			Active = false,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = chain.red and PAL.AccentDeep or PAL.AccentDeep,
			BackgroundTransparency = 0.88,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(cx, cy),
			Rotation = rotation,
			Size = UDim2.fromOffset(math.max(8, length), 8),
			ZIndex = 2,
		}, root)
		rounded(halo, 4)
		halos[#halos + 1] = halo
		local seg: any = new("Frame", {
			Name = "BoltSegment",
			Active = false,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = chain.red and PAL.AccentSoft or PAL.Accent,
			BackgroundTransparency = 0.4,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(cx, cy),
			Rotation = rotation,
			Size = UDim2.fromOffset(math.max(8, length), 2),
			ZIndex = 2,
		}, root)
		rounded(seg, 1)
		segments[#segments + 1] = seg
	end
	return { segments = segments, halos = halos, joints = joints, red = chain.red == true }
end

local buildBackground: any

buildBackground = function(ctx: any, content: Instance)
	local root: any = new("Frame", {
		Name = "BackgroundFx",
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 1,
	}, content)
	ctx.bgFxRoot = root

	local glowRoot: any = new("Frame", {
		Name = "AmbientGlow",
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 1,
	}, root)
	local glows: any = {}
	local addGlow: any
	addGlow = function(x: number, y: number, w: number, h: number, rotation: number, color: Color3, base: number)
		local glow: any = new("Frame", {
			Name = "Glow",
			Active = false,
			BackgroundColor3 = color,
			BackgroundTransparency = base,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(x, y),
			Rotation = rotation,
			Size = UDim2.fromOffset(w, h),
			ZIndex = 1,
		}, glowRoot)
		new("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.55, 0.4),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Rotation = 55,
		}, glow)
		glows[#glows + 1] = { frame = glow, base = base }
	end
	addGlow(430, -130, 320, 260, 18, PAL.Accent, 0.94)
	addGlow(-120, 340, 340, 280, -22, PAL.AccentDeep, 0.9)
	addGlow(250, 160, 280, 230, 35, PAL.Ember, 0.966)
	ctx.bgGlows = glows

	local gridUri: any = loadEmbeddedAsset("ui_grid_dots_png", "sigmaandskibidi_grid_dots.png", GRID_DOTS_B64)
	local gridTile: any = new("ImageLabel", {
		Name = "GridTile",
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Image = gridUri or "",
		ScaleType = Enum.ScaleType.Tile,
		TileSize = UDim2.fromOffset(24, 24),
		ImageTransparency = 0.87,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(688, 548),
		ZIndex = 2,
	}, root)
	ctx.bgGrid = gridTile
	if not gridUri then
		for row = 0, 7 do
			for col = 0, 11 do
				local red: any = ((col * 7 + row * 11) % 9) == 0
				local dot: any = new("Frame", {
					Name = "GridDot",
					Active = false,
					BackgroundColor3 = red and PAL.AccentDeep or PAL.Muted,
					BackgroundTransparency = red and 0.5 or 0.86,
					BorderSizePixel = 0,
					Position = UDim2.fromOffset(18 + col * 56, 18 + row * 68),
					Size = UDim2.fromOffset(2, 2),
					ZIndex = 2,
				}, gridTile)
				rounded(dot, 1)
			end
		end
	end

	local boltRoot: any = new("Frame", {
		Name = "EnergyBolts",
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
	}, root)
	local bolts: any = {}
	for index = 1, #BG_BOLT_CHAINS do
		bolts[index] = buildBolt(boltRoot, BG_BOLT_CHAINS[index])
	end
	ctx.bgBolts = bolts
	ctx.bgFxRoot.Visible = ctx.options.dots ~= false
end

local computeFitScale: any

computeFitScale = function(ctx: any)
	local size: any = ctx.screenGui.AbsoluteSize
	local vx: any = size.X > 0 and size.X or 1280
	local vy: any = size.Y > 0 and size.Y or 720
	ctx.fitScale = math.clamp(math.min((vx - 16) / 920, (vy - 16) / 600), 0.4, 1)
	return ctx.fitScale
end

local viewportSize: any

viewportSize = function(ctx: any): (number, number)
	local size: any = ctx.screenGui.AbsoluteSize
	local vx: any = size.X > 0 and size.X or 1280
	local vy: any = size.Y > 0 and size.Y or 720
	return vx, vy
end

local clampChipPosition: any

clampChipPosition = function(ctx: any, x: number, y: number): (number, number)
	local vx, vy = viewportSize(ctx)
	local chipW: any = 70
	local chipH: any = 36
	local maxX: any = math.max(8, vx - chipW - 8)
	local maxY: any = math.max(8, vy - chipH - 8)
	return math.clamp(x, 8, maxX), math.clamp(y, 8, maxY)
end

local savedChipPosition: any

savedChipPosition = function(ctx: any): (number, number)
	local saved: any = getgenv().sigmaandskibidifights_restore_pos
	if type(saved) == "table" then
		local sx: any = tonumber(saved.X)
		local sy: any = tonumber(saved.Y)
		if sx and sy then
			return clampChipPosition(ctx, sx, sy)
		end
	end
	return clampChipPosition(ctx, 18, 148)
end

local placeRestoreChip: any

placeRestoreChip = function(ctx: any)
	local x, y = savedChipPosition(ctx)
	ctx.restoreChip.Position = UDim2.fromOffset(x, y)
	ctx.restoreChip.BackgroundTransparency = 0
	ctx.restoreLabel.TextTransparency = 0
	ctx.restoreStroke.Transparency = 0
	ctx.chipScale.Scale = 0.78
	ctx.restoreChip.Visible = true
end

local openWindow: any

openWindow = function(ctx: any)
	if ctx.destroyed or ctx.gui == nil then
		return
	end
	if ctx.gui.visible and not ctx.closing then
		return
	end
	cancelCapture(ctx)
	ctx.closing = false
	ctx.gui.visible = true
	ctx.transitionToken = ctx.transitionToken + 1
	local token: any = ctx.transitionToken
	computeFitScale(ctx)
	ctx.windowScale.Scale = ctx.fitScale * 0.94
	ctx.window.Visible = true
	ctx.shade.Visible = true
	ctx.shade.BackgroundTransparency = 0
	TweenService:Create(ctx.shade, TweenInfo.new(0.30, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
	TweenService:Create(ctx.windowScale, TweenInfo.new(0.36, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Scale = ctx.fitScale }):Play()
	if ctx.restoreChip.Visible then
		TweenService:Create(ctx.chipScale, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.8 }):Play()
		TweenService:Create(ctx.restoreChip, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(ctx.restoreStroke, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
		TweenService:Create(ctx.restoreLabel, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { TextTransparency = 1 }):Play()
	end
	task.delay(0.34, function()
		if ctx.destroyed or token ~= ctx.transitionToken then
			return
		end
		ctx.shade.Visible = false
		ctx.shade.BackgroundTransparency = 1
		if ctx.restoreChip.Visible then
			ctx.restoreChip.Visible = false
			ctx.chipScale.Scale = 1
			ctx.restoreChip.BackgroundTransparency = 0
			ctx.restoreLabel.TextTransparency = 0
			ctx.restoreStroke.Transparency = 0
		end
	end)
	if ctx.refreshAll then
		ctx.refreshAll()
	end
end

local closeWindow: any

closeWindow = function(ctx: any)
	if ctx.destroyed or ctx.gui == nil then
		return
	end
	if not ctx.gui.visible or ctx.closing then
		return
	end
	cancelCapture(ctx)
	if ctx.toastLabel then
		ctx.toastLabel.Visible = false
		ctx.toastExpires = 0
	end
	ctx.closing = true
	ctx.gui.visible = false
	ctx.transitionToken = ctx.transitionToken + 1
	local token: any = ctx.transitionToken
	ctx.shade.Visible = true
	ctx.shade.BackgroundTransparency = 1
	placeRestoreChip(ctx)
	TweenService:Create(ctx.shade, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0 }):Play()
	TweenService:Create(ctx.windowScale, TweenInfo.new(0.30, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = ctx.fitScale * 0.94 }):Play()
	TweenService:Create(ctx.chipScale, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(0.30, function()
		if ctx.destroyed or token ~= ctx.transitionToken then
			return
		end
		ctx.window.Visible = false
		ctx.shade.Visible = false
		ctx.shade.BackgroundTransparency = 1
		ctx.closing = false
	end)
end

local showNavPage: any

showNavPage = function(ctx: any, id: string)
	if ctx.destroyed or ctx.currentPage == id or not ctx.pages[id] then
		return
	end
	local previous: any = ctx.currentPage
	local first: any = previous == nil
	local fromRight: any = true
	if previous ~= nil then
		fromRight = (PAGE_ORDER[id] or 1) > (PAGE_ORDER[previous] or 0)
	end
	ctx.currentPage = id
	for pageId, page in pairs(ctx.pages) do
		local activeTween: any = ctx.pageTweens[pageId]
		if activeTween then
			pcall(function()
				activeTween:Cancel()
			end)
			ctx.pageTweens[pageId] = nil
		end
		if pageId == id then
			page.Visible = true
			if first then
				page.Position = UDim2.fromOffset(0, 0)
			else
				page.Position = UDim2.fromOffset(fromRight and 14 or -14, 0)
				local tw: any = TweenService:Create(page, TWEEN_PAGE, { Position = UDim2.fromOffset(0, 0) })
				ctx.pageTweens[pageId] = tw
				tw:Play()
			end
		else
			page.Visible = false
			page.Position = UDim2.fromOffset(0, 0)
		end
	end
	local indicatorY: any = (PAGE_Y[id] or 32) + 7
	if first then
		ctx.navIndicator.Position = UDim2.fromOffset(7, indicatorY)
	else
		TweenService:Create(ctx.navIndicator, TWEEN_NAV, { Position = UDim2.fromOffset(7, indicatorY) }):Play()
	end
	for navId, nav in pairs(ctx.navs) do
		nav.setActive(navId == id)
	end
	if ctx.refreshAll then
		ctx.refreshAll()
	end
end

local refreshAll: any

refreshAll = function(ctx: any)
	if ctx.destroyed or ctx.gui == nil then
		return
	end
	for index = 1, #ctx.refreshers do
		local ok, err = pcall(ctx.refreshers[index])
		if not ok then
			ctx.refreshErrorCount = (ctx.refreshErrorCount or 0) + 1
			if ctx.refreshErrorCount <= 3 then
				warn("SigmaAndSkibidi Fights GUI refresh error: " .. tostring(err))
			end
		end
	end
end

local destroyGui: any

destroyGui = function(ctx: any)
	if ctx.destroyed then
		return
	end
	ctx.destroyed = true
	ctx.transitionToken = ctx.transitionToken + 1
	cancelCapture(ctx)
	if ctx.gui then
		ctx.gui.visible = false
	end
	for index = 1, #ctx.connections do
		local connection: any = ctx.connections[index]
		pcall(function()
			connection:Disconnect()
		end)
	end
	table.clear(ctx.connections)
	for pageId, tw in pairs(ctx.pageTweens) do
		pcall(function()
			tw:Cancel()
		end)
		ctx.pageTweens[pageId] = nil
	end
	if ctx.hudGui then
		pcall(function()
			ctx.hudGui:Destroy()
		end)
		ctx.hudGui = nil
	end
	if ctx.screenGui then
		pcall(function()
			ctx.screenGui:Destroy()
		end)
		ctx.screenGui = nil
	end
	ctx.window = nil
	ctx.content = nil
	ctx.restoreChip = nil
	ctx.toastLabel = nil
	ctx.bgFxRoot = nil
	ctx.bgGrid = nil
	ctx.bgBolts = nil
	ctx.bgGlows = nil
end
function Gui.build(api: any): any
	if not PlayerGui then
		error("SigmaAndSkibidi Fights GUI requires PlayerGui")
	end
	local oldGui: any = PlayerGui:FindFirstChild("SigmaAndSkibidiFightsGui")
	if oldGui then
		oldGui:Destroy()
	end
	local oldHud: any = PlayerGui:FindFirstChild("SigmaAndSkibidiFightsHud")
	if oldHud then
		oldHud:Destroy()
	end

	local savedDots: any = true
	pcall(function()
		if getgenv().sigmaandskibidifights_dots == false then
			savedDots = false
		end
	end)
	local ctx: {[string]: any} = {
		api = api,
		config = (api and api.config) or CONFIG,
		defaults = SSF.Defaults,
		options = { hud = false, dots = savedDots },
		connections = {},
		refreshers = {},
		sheens = {},
		pages = {},
		pageTweens = {},
		navs = {},
		captureTarget = nil,
		captureLockUntil = 0,
		closing = false,
		destroyed = false,
		transitionToken = 0,
		fitScale = 1,
		currentPage = nil,
		resetArmedUntil = 0,
		unloadArmedUntil = 0,
		toastExpires = 0,
		nextRefresh = 0,
		nextDotAt = 0,
		refreshErrorCount = 0,
	}

	local gui: {[string]: any} = {
		visible = true,
		options = ctx.options,
		setVisible = function(value: any)
			if value == true then
				openWindow(ctx)
			else
				closeWindow(ctx)
			end
		end,
		refresh = function()
			refreshAll(ctx)
		end,
		destroy = function()
			destroyGui(ctx)
		end,
		isCapturing = function(): boolean
			return ctx.captureTarget ~= nil or os.clock() < ctx.captureLockUntil
		end,
	}
	ctx.gui = gui
	ctx.showPage = function(id: string)
		showNavPage(ctx, id)
	end
	ctx.refreshAll = function()
		refreshAll(ctx)
	end
	ctx.setHud = function(on: any)
		ctx.options.hud = on == true
		pcall(function()
			getgenv().sigmaandskibidifights_hud = ctx.options.hud
		end)
		refreshAll(ctx)
	end
	ctx.setDots = function(on: any)
		ctx.options.dots = on == true
		if ctx.bgFxRoot then
			ctx.bgFxRoot.Visible = ctx.options.dots
		end
		pcall(function()
			getgenv().sigmaandskibidifights_dots = ctx.options.dots
		end)
		refreshAll(ctx)
	end

	local screenGui: any = new("ScreenGui", {
		Name = "SigmaAndSkibidiFightsGui",
		DisplayOrder = 50,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, PlayerGui)
	ctx.screenGui = screenGui

	local shade: any = new("Frame", {
		Name = "Shade",
		Active = true,
		BackgroundColor3 = PAL.BaseDeep,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		ZIndex = 60,
	}, screenGui)
	ctx.shade = shade

	local window: any = new("Frame", {
		Name = "Window",
		Active = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(920, 600),
		ZIndex = 2,
	}, screenGui)
	ctx.window = window
	rounded(window, 10)
	stroke(window, PAL.Stroke, 1)
	paintGradient(window, Color3.fromRGB(12, 14, 20), PAL.BaseDeep, 90)
	local windowScale: any = new("UIScale", { Scale = 1 }, window)
	ctx.windowScale = windowScale

	local titleBar: any = new("Frame", {
		Name = "TitleBar",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(920, 52),
		ZIndex = 4,
	}, window)
	paintGradient(titleBar, Color3.fromRGB(43, 49, 64), Color3.fromRGB(11, 13, 18), 90)
	new("Frame", {
		Name = "TopHairline",
		Active = false,
		BackgroundColor3 = PAL.White,
		BackgroundTransparency = 0.86,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(8, 0),
		Size = UDim2.fromOffset(904, 1),
		ZIndex = 7,
	}, titleBar)
	new("Frame", {
		Name = "BottomBorder",
		Active = false,
		BackgroundColor3 = PAL.StrokeSoft,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 51),
		Size = UDim2.fromOffset(920, 1),
		ZIndex = 5,
	}, titleBar)
	local accentUnderline: any = new("Frame", {
		Name = "AccentUnderline",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 51),
		Size = UDim2.fromOffset(340, 1),
		ZIndex = 6,
	}, titleBar)
	paintGradient(accentUnderline, PAL.AccentHover, PAL.AccentDeep, 0)
	local titleSweep: any = new("Frame", {
		Name = "TitleSweep",
		Active = false,
		BackgroundColor3 = PAL.AccentSoft,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(-180, 51),
		Size = UDim2.fromOffset(180, 1),
		ZIndex = 6,
	}, titleBar)
	new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.15),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, titleSweep)
	ctx.titleSweep = titleSweep

	local emblem: any = new("Frame", {
		Name = "Emblem",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(16, 9),
		Size = UDim2.fromOffset(34, 34),
		ZIndex = 7,
	}, titleBar)
	rounded(emblem, 8)
	stroke(emblem, PAL.AccentSoft, 1, 0.45)
	paintGradient(emblem, PAL.AccentHover, PAL.AccentDeep, 90)
	makeLabel({
		Parent = emblem,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		Font = FONT_HEAD,
		Text = "S",
		TextColor3 = PAL.Text,
		TextSize = 21,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 8,
	})
	makeLabel({
		Parent = titleBar,
		Position = UDim2.fromOffset(58, 5),
		Size = UDim2.fromOffset(300, 24),
		Font = FONT_HEAD,
		RichText = true,
		Text = "SIGMA<font color=\"#ff5c66\">AND</font>SKIBIDI <font color=\"#ff8288\">FIGHTS</font>",
		TextColor3 = PAL.Text,
		TextSize = 20,
		ZIndex = 7,
	})
	makeLabel({
		Parent = titleBar,
		Position = UDim2.fromOffset(59, 28),
		Size = UDim2.fromOffset(260, 12),
		Font = FONT_BOLD,
		Text = "TSB AUTO FIGHT - v" .. SSF.Version,
		TextColor3 = PAL.Dim,
		TextSize = 8,
		ZIndex = 7,
	})
	local dragBar: any = makeButton({
		Parent = titleBar,
		Name = "DragBar",
		Position = UDim2.fromOffset(252, 0),
		Size = UDim2.fromOffset(300, 52),
		Text = "",
		ZIndex = 8,
	})
	ctx.dragBar = dragBar

	local pingChip: any = new("Frame", {
		Name = "PingChip",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(566, 13),
		Size = UDim2.fromOffset(94, 26),
		ZIndex = 10,
	}, titleBar)
	rounded(pingChip, 13)
	stroke(pingChip, PAL.Stroke, 1)
	paintGradient(pingChip, Color3.fromRGB(23, 26, 36), PAL.BaseDeep, 90)
	local pingDot: any = new("Frame", {
		Name = "PingDot",
		Active = false,
		BackgroundColor3 = PAL.Dim,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(11, 11),
		Size = UDim2.fromOffset(5, 5),
		ZIndex = 11,
	}, pingChip)
	rounded(pingDot, 3)
	makeLabel({ Parent = pingChip, Position = UDim2.fromOffset(21, 8), Size = UDim2.fromOffset(32, 10), Font = FONT_BOLD, Text = "PING", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 11 })
	local pingChipLabel: any = makeLabel({ Parent = pingChip, Position = UDim2.fromOffset(48, 3), Size = UDim2.fromOffset(38, 20), Font = FONT_HEAD, Text = "-- ms", TextColor3 = PAL.Dim, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 11 })
	ctx.pingDot = pingDot
	ctx.pingChipLabel = pingChipLabel

	local keyChip: any = new("Frame", {
		Name = "KeyChip",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(668, 13),
		Size = UDim2.fromOffset(100, 26),
		ZIndex = 10,
	}, titleBar)
	rounded(keyChip, 13)
	stroke(keyChip, PAL.Stroke, 1)
	paintGradient(keyChip, Color3.fromRGB(23, 26, 36), PAL.BaseDeep, 90)
	makeLabel({ Parent = keyChip, Position = UDim2.fromOffset(10, 8), Size = UDim2.fromOffset(40, 10), Font = FONT_BOLD, Text = "TOGGLE", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 11 })
	local keyBadge: any = new("Frame", {
		Name = "Badge",
		Active = false,
		BackgroundColor3 = PAL.BaseDeep,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(50, 4),
		Size = UDim2.fromOffset(42, 18),
		ZIndex = 11,
	}, keyChip)
	rounded(keyBadge, 4)
	stroke(keyBadge, PAL.StrokeSoft, 1)
	local topKeyLabel: any = makeLabel({ Parent = keyBadge, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromScale(1, 1), Font = FONT_HEAD, Text = "E", TextColor3 = PAL.AccentSoft, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 12 })
	ctx.topKeyLabel = topKeyLabel

	local hideButton: any = makeButton({
		Parent = titleBar,
		Name = "HideButton",
		Position = UDim2.fromOffset(796, 12),
		Size = UDim2.fromOffset(108, 28),
		BackgroundColor3 = PAL.SurfaceHi,
		BackgroundTransparency = 0,
		Font = FONT_BOLD,
		Text = "HIDE GUI",
		TextColor3 = PAL.Muted,
		TextSize = 9,
		ZIndex = 10,
	})
	rounded(hideButton, 14)
	local hideStroke: any = stroke(hideButton, PAL.Stroke, 1)
	attachPress(ctx, hideButton)
	track(ctx, hideButton.MouseEnter, function()
		TweenService:Create(hideButton, TWEEN_FAST, { BackgroundColor3 = PAL.RaisedHover, BackgroundTransparency = 0 }):Play()
		TweenService:Create(hideStroke, TWEEN_FAST, { Color = PAL.Muted }):Play()
		hideButton.TextColor3 = PAL.Text
	end)
	track(ctx, hideButton.MouseLeave, function()
		TweenService:Create(hideButton, TWEEN_FAST, { BackgroundColor3 = PAL.SurfaceHi, BackgroundTransparency = 0 }):Play()
		TweenService:Create(hideStroke, TWEEN_FAST, { Color = PAL.Stroke }):Play()
		hideButton.TextColor3 = PAL.Muted
	end)
	track(ctx, hideButton.Activated, function()
		if ctx.gui then
			ctx.gui.setVisible(false)
		end
	end)

	local sidebar: any = new("Frame", {
		Name = "Sidebar",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 52),
		Size = UDim2.fromOffset(232, 548),
		ZIndex = 4,
	}, window)
	paintGradient(sidebar, Color3.fromRGB(20, 23, 33), PAL.BaseDeep, 90)
	new("Frame", {
		Name = "Edge",
		Active = false,
		BackgroundColor3 = PAL.StrokeSoft,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(231, 0),
		Size = UDim2.fromOffset(1, 548),
		ZIndex = 5,
	}, sidebar)
	makeLabel({ Parent = sidebar, Position = UDim2.fromOffset(16, 18), Size = UDim2.fromOffset(200, 11), Font = FONT_BOLD, Text = "NAVIGATION", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 6 })
	local navIndicator: any = new("Frame", {
		Name = "NavIndicator",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(7, 39),
		Size = UDim2.fromOffset(4, 24),
		ZIndex = 6,
	}, sidebar)
	rounded(navIndicator, 2)
	paintGradient(navIndicator, PAL.AccentHover, PAL.AccentDeep, 90)
	ctx.navIndicator = navIndicator

	local navDefs: any = {
		{ id = "home", index = "01", label = "HOME", sub = "OVERVIEW" },
		{ id = "main", index = "02", label = "MAIN", sub = "AUTO FIGHT" },
		{ id = "block", index = "03", label = "BLOCK", sub = "HUMANIZED" },
		{ id = "brain", index = "04", label = "BRAIN", sub = "LEARNING" },
		{ id = "extras", index = "05", label = "EXTRAS", sub = "TOOLS" },
		{ id = "settings", index = "06", label = "SETTINGS", sub = "INTERFACE" },
	}
	for index, def in ipairs(navDefs) do
		local navY: any = 32 + (index - 1) * 42
		ctx.navs[def.id] = makeNav(ctx, sidebar, def, navY)
	end

	local statusCard: any = makePanel(ctx, sidebar, 14, 288, 204, 128, { radius = 8 })
	local sideRing: any = new("Frame", {
		Name = "StatusRing",
		Active = false,
		BackgroundColor3 = PAL.Dim,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 12),
		Size = UDim2.fromOffset(12, 12),
		ZIndex = 6,
	}, statusCard)
	rounded(sideRing, 6)
	local sideDot: any = new("Frame", {
		Name = "StatusDot",
		Active = false,
		BackgroundColor3 = PAL.Dim,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(15, 15),
		Size = UDim2.fromOffset(6, 6),
		ZIndex = 7,
	}, statusCard)
	rounded(sideDot, 3)
	ctx.sideRing = sideRing
	ctx.sideDot = sideDot
	makeLabel({ Parent = statusCard, Position = UDim2.fromOffset(30, 12), Size = UDim2.fromOffset(150, 11), Font = FONT_BOLD, Text = "STATUS", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 6 })
	ctx.sideStatusLabel = makeLabel({ Parent = statusCard, Position = UDim2.fromOffset(14, 28), Size = UDim2.fromOffset(176, 26), Font = FONT_HEAD, Text = "STANDBY", TextColor3 = PAL.Dim, TextSize = 20, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 6 })
	addDivider(statusCard, 14, 60, 176)
	makeLabel({ Parent = statusCard, Position = UDim2.fromOffset(14, 70), Size = UDim2.fromOffset(90, 11), Font = FONT_BOLD, Text = "TOGGLE KEY", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 6 })
	ctx.sideKeyLabel = makeLabel({ Parent = statusCard, Position = UDim2.fromOffset(108, 66), Size = UDim2.fromOffset(82, 18), Font = FONT_HEAD, Text = "E", TextColor3 = PAL.AccentSoft, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 })
	addDivider(statusCard, 14, 88, 176)
	makeLabel({ Parent = statusCard, Position = UDim2.fromOffset(14, 98), Size = UDim2.fromOffset(90, 11), Font = FONT_BOLD, Text = "PING", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 6 })
	ctx.sidePingLabel = makeLabel({ Parent = statusCard, Position = UDim2.fromOffset(108, 94), Size = UDim2.fromOffset(82, 18), Font = FONT_HEAD, Text = "-- ms", TextColor3 = PAL.Dim, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 })

	makeLabel({ Parent = sidebar, Position = UDim2.fromOffset(14, 512), Size = UDim2.fromOffset(204, 14), Font = FONT_BOLD, Text = "v" .. SSF.Version .. " - TSB AUTO FIGHT", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 })
	makeLabel({
		Parent = sidebar,
		Position = UDim2.fromOffset(14, 528),
		Size = UDim2.fromOffset(204, 16),
		Font = FONT_BOLD,
		Text = "Auto Block: Original work by Ayer (@aristooey)",
		TextColor3 = PAL.Muted,
		TextSize = 7,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 6,
	})

	local content: any = new("Frame", {
		Name = "Content",
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Position = UDim2.fromOffset(232, 52),
		Size = UDim2.fromOffset(688, 548),
		ZIndex = 3,
	}, window)
	ctx.content = content
	local ambient: any = new("Frame", {
		Name = "Ambient",
		Active = false,
		BackgroundColor3 = PAL.Accent,
		BackgroundTransparency = 0.95,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(430, -130),
		Rotation = 18,
		Size = UDim2.fromOffset(320, 260),
		ZIndex = 1,
	}, content)
	new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Rotation = 45,
	}, ambient)
	buildBackground(ctx, content)

	local restoreChip: any = makeButton({
		Name = "RestoreChip",
		Parent = screenGui,
		Position = UDim2.fromOffset(18, 148),
		Size = UDim2.fromOffset(70, 36),
		BackgroundColor3 = PAL.SurfaceHi,
		BackgroundTransparency = 0,
		Visible = false,
		ZIndex = 70,
	})
	rounded(restoreChip, 8)
	local restoreStroke: any = stroke(restoreChip, PAL.AccentDeep, 1)
	local restoreLabel: any = makeLabel({
		Parent = restoreChip,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		Font = FONT_HEAD,
		Text = "S&S",
		TextColor3 = PAL.AccentSoft,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 72,
	})
	local chipScale: any = new("UIScale", { Scale = 1 }, restoreChip)
	ctx.restoreChip = restoreChip
	ctx.restoreStroke = restoreStroke
	ctx.restoreLabel = restoreLabel
	ctx.chipScale = chipScale

	local toast: any = makeLabel({
		Name = "Toast",
		Parent = screenGui,
		AnchorPoint = Vector2.new(0.5, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = PAL.BaseDeep,
		BackgroundTransparency = 0.04,
		BorderSizePixel = 0,
		Font = FONT_BOLD,
		Position = UDim2.new(0.5, 0, 0, 62),
		Size = UDim2.new(0, 0, 0, 26),
		Text = "",
		TextColor3 = PAL.AccentSoft,
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		Visible = false,
		ZIndex = 80,
	})
	rounded(toast, 6)
	stroke(toast, PAL.AccentDeep, 1)
	padding(toast, 14, 14, 0, 0)
	ctx.toastLabel = toast

	buildHud(ctx)

	buildHome(ctx, makePage(ctx, "home"))
	buildMain(ctx, makePage(ctx, "main"))
	buildBlock(ctx, makePage(ctx, "block"))
	buildBrain(ctx, makePage(ctx, "brain"))
	buildExtras(ctx, makePage(ctx, "extras"))
	buildSettings(ctx, makePage(ctx, "settings"))

	addRefresher(ctx, function()
		local config: any = ctx.config
		local ms: any = pingMilliseconds()
		local pText: any = pingText(ms)
		local pColor: any = pingColor(ms)
		ctx.pingChipLabel.Text = pText
		ctx.pingChipLabel.TextColor3 = pColor
		ctx.pingDot.BackgroundColor3 = pColor
		ctx.sidePingLabel.Text = pText
		ctx.sidePingLabel.TextColor3 = pColor
		ctx.topKeyLabel.Text = keyLabel(config.Keys.Toggle)
		ctx.sideKeyLabel.Text = keyLabel(config.Keys.Toggle)

		local fightOn: any = config.Fights.Enabled == true
		local blockOn: any = config.AutoBlock.Enabled == true
		local trainingOn: any = config.Brain.Training == true
		local status: any = "STANDBY"
		local color: any = PAL.Dim
		if fightOn then
			status = trainingOn and "TRAINING" or "ARMED"
			color = trainingOn and PAL.Success or PAL.AccentSoft
		elseif blockOn then
			status = "BLOCK ONLY"
			color = PAL.Ember
		end
		ctx.sideStatusLabel.Text = status
		ctx.sideStatusLabel.TextColor3 = color
		ctx.sideDot.BackgroundColor3 = color
		ctx.sideRing.BackgroundColor3 = color
		updateHud(ctx)
	end)

	local windowDragging: any = false
	local dragStartMouse: any = Vector2.zero
	local dragStartCenter: any = Vector2.zero
	local chipDragging: any = false
	local chipMoved: any = false
	local chipStartMouse: any = Vector2.zero
	local chipStartPos: any = Vector2.zero

	track(ctx, dragBar.InputBegan, function(inputObject: any)
		if inputObject.UserInputType == Enum.UserInputType.MouseButton1 or inputObject.UserInputType == Enum.UserInputType.Touch then
			windowDragging = true
			dragStartMouse = Vector2.new(inputObject.Position.X, inputObject.Position.Y)
			local absPos: any = ctx.window.AbsolutePosition
			local absSize: any = ctx.window.AbsoluteSize
			local basePos: any = ctx.screenGui.AbsolutePosition
			dragStartCenter = Vector2.new(absPos.X - basePos.X + absSize.X / 2, absPos.Y - basePos.Y + absSize.Y / 2)
		end
	end)

	track(ctx, restoreChip.InputBegan, function(inputObject: any)
		if inputObject.UserInputType == Enum.UserInputType.MouseButton1 or inputObject.UserInputType == Enum.UserInputType.Touch then
			chipDragging = true
			chipMoved = false
			chipStartMouse = Vector2.new(inputObject.Position.X, inputObject.Position.Y)
			local absPos: any = restoreChip.AbsolutePosition
			local basePos: any = screenGui.AbsolutePosition
			chipStartPos = Vector2.new(absPos.X - basePos.X, absPos.Y - basePos.Y)
		end
	end)

	track(ctx, restoreChip.MouseEnter, function()
		if not chipDragging then
			TweenService:Create(restoreChip, TWEEN_FAST, { BackgroundColor3 = PAL.RaisedHover }):Play()
			TweenService:Create(restoreStroke, TWEEN_FAST, { Color = PAL.AccentSoft }):Play()
		end
	end)
	track(ctx, restoreChip.MouseLeave, function()
		if not chipDragging then
			TweenService:Create(restoreChip, TWEEN_FAST, { BackgroundColor3 = PAL.SurfaceHi }):Play()
			TweenService:Create(restoreStroke, TWEEN_FAST, { Color = PAL.AccentDeep }):Play()
		end
	end)

	track(ctx, UserInputService.InputChanged, function(inputObject: any)
		local isMove: any = inputObject.UserInputType == Enum.UserInputType.MouseMovement or inputObject.UserInputType == Enum.UserInputType.Touch
		if not isMove then
			return
		end
		local mousePos: any = Vector2.new(inputObject.Position.X, inputObject.Position.Y)
		local delta: any = mousePos - dragStartMouse
		if windowDragging then
			local vx, vy = viewportSize(ctx)
			local absSize: any = ctx.window.AbsoluteSize
			local ww: any = absSize.X > 0 and absSize.X or (920 * ctx.fitScale)
			local wh: any = absSize.Y > 0 and absSize.Y or (600 * ctx.fitScale)
			local minX: any = ww / 2 + 8
			local maxX: any = math.max(minX, vx - ww / 2 - 8)
			local minY: any = wh / 2 + 8
			local maxY: any = math.max(minY, vy - wh / 2 - 8)
			local cx: any = math.clamp(dragStartCenter.X + delta.X, minX, maxX)
			local cy: any = math.clamp(dragStartCenter.Y + delta.Y, minY, maxY)
			ctx.window.Position = UDim2.fromOffset(cx, cy)
		end
		if chipDragging then
			local chipDelta: any = mousePos - chipStartMouse
			if chipDelta.Magnitude > 3 then
				chipMoved = true
			end
			if chipMoved then
				local x, y = clampChipPosition(ctx, chipStartPos.X + chipDelta.X, chipStartPos.Y + chipDelta.Y)
				ctx.restoreChip.Position = UDim2.fromOffset(x, y)
			end
		end
	end)

	track(ctx, UserInputService.InputEnded, function(inputObject: any)
		if inputObject.UserInputType ~= Enum.UserInputType.MouseButton1 and inputObject.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		if windowDragging then
			windowDragging = false
		end
		if chipDragging then
			chipDragging = false
			if chipMoved then
				local pos: any = ctx.restoreChip.Position
				local x, y = clampChipPosition(ctx, pos.X.Offset, pos.Y.Offset)
				ctx.restoreChip.Position = UDim2.fromOffset(x, y)
				pcall(function()
					getgenv().sigmaandskibidifights_restore_pos = { X = x, Y = y }
				end)
				TweenService:Create(ctx.restoreChip, TWEEN_FAST, { BackgroundColor3 = PAL.SurfaceHi }):Play()
				TweenService:Create(ctx.restoreStroke, TWEEN_FAST, { Color = PAL.AccentDeep }):Play()
			else
				openWindow(ctx)
			end
			chipMoved = false
		end
	end)

	track(ctx, screenGui:GetPropertyChangedSignal("AbsoluteSize"), function()
		if ctx.destroyed then
			return
		end
		computeFitScale(ctx)
		if ctx.gui and ctx.gui.visible and not ctx.closing then
			ctx.windowScale.Scale = ctx.fitScale
		end
		if ctx.restoreChip and ctx.restoreChip.Visible and not chipDragging then
			local pos: any = ctx.restoreChip.Position
			local x, y = clampChipPosition(ctx, pos.X.Offset, pos.Y.Offset)
			ctx.restoreChip.Position = UDim2.fromOffset(x, y)
		end
	end)

	track(ctx, UserInputService.InputBegan, function(inputObject: any, _gameProcessed: boolean)
		handleCaptureInput(ctx, inputObject)
	end)

	track(ctx, RunService.RenderStepped, function()
		if ctx.destroyed then
			return
		end
		local now: any = os.clock()
		if ctx.toastLabel and ctx.toastLabel.Visible and now >= (ctx.toastExpires or 0) then
			ctx.toastLabel.Visible = false
		end
		if ctx.gui and ctx.gui.visible and not ctx.closing then
			for index = 1, #ctx.sheens do
				local sheenGradient: any = ctx.sheens[index]
				if sheenGradient then
					local phase: any = (now * 0.115 + index * 0.173) % 1
					sheenGradient.Offset = Vector2.new(-0.9 + phase * 1.8, 0)
				end
			end
			if ctx.titleSweep then
				local cycle: any = now % 5.2
				local p: any = math.min(1, cycle / 3.4)
				local eased: any = p * p * (3 - 2 * p)
				ctx.titleSweep.Position = UDim2.fromOffset(-180 + eased * 1100, 51)
			end
			if ctx.sideRing then
				local pulse: any = 0.5 + 0.5 * math.sin(now * 2.6)
				ctx.sideRing.BackgroundTransparency = 0.35 + pulse * 0.5
			end
			if ctx.options.dots ~= false and now >= (ctx.nextDotAt or 0) then
				ctx.nextDotAt = now + 0.08
				local grid: any = ctx.bgGrid
				if grid then
					local shimmer: any = 0.5 + 0.5 * math.sin(now * 1.35)
					grid.ImageTransparency = 0.8 + shimmer * 0.12
				end
				local bolts: any = ctx.bgBolts
				if bolts then
					for index = 1, #bolts do
						local bolt: any = bolts[index]
						local pulse: any = 0.5 + 0.5 * math.sin(now * 3.4 + index * 1.9)
						local count: any = #bolt.segments
						for s = 1, count do
							local travel: any = (now * 4.2 + index * 0.37 - s * 0.16) % 2
							local flick: any = math.abs(travel - 1)
							bolt.segments[s].BackgroundTransparency = 0.3 + flick * 0.55 + (1 - pulse) * 0.08
							bolt.halos[s].BackgroundTransparency = 0.82 + flick * 0.12
						end
						for j = 1, #bolt.joints do
							bolt.joints[j].BackgroundTransparency = 0.22 + (1 - pulse) * 0.5
						end
					end
				end
				local glows: any = ctx.bgGlows
				if glows then
					for index = 1, #glows do
						local glow: any = glows[index]
						local pulse: any = 0.5 + 0.5 * math.sin(now * 1.15 + index * 2.1)
						glow.frame.BackgroundTransparency = math.clamp(glow.base + pulse * 0.04, 0, 1)
					end
				end
			end
		end
		if now >= (ctx.nextRefresh or 0) then
			ctx.nextRefresh = now + 0.2
			if ctx.refreshAll then
				ctx.refreshAll()
			end
		end
	end)

	computeFitScale(ctx)
	ctx.windowScale.Scale = ctx.fitScale
	ctx.showPage("home")
	ctx.refreshAll()
	return gui
end

SSF.Gui = Gui