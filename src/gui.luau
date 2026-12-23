-- Gui: blackflash-style control panel for SigmaAndSkibidi Fights
local Gui: any = {}

local PAL: any = {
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

local FONT_HEAD = "__ssf_head"
local FONT_BODY = "__ssf_body"
local FONT_BOLD = "__ssf_bold"

local RAJDHANI = (function(): Enum.Font?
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

local function resolveFont(marker: string): (Enum.Font, Enum.FontWeight?)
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

local TWEEN_PRESS = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TWEEN_UP = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TWEEN_FAST = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TWEEN_MED = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TWEEN_PAGE = TweenInfo.new(0.22, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out)
local TWEEN_NAV = TweenInfo.new(0.24, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out)

local PAGE_ORDER = { home = 1, main = 2, block = 3, brain = 4, settings = 5 }
local PAGE_Y = { home = 42, main = 92, block = 142, brain = 192, settings = 242 }

local KEY_LABELS = {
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

local TARGET_NAMES = {
	Toggle = "Toggle Engine",
	Gui = "Show / Hide GUI",
	AutoBlock = "Auto Block",
}

local RESERVED_KEYS = {
	[Enum.KeyCode.Unknown] = true,
	[Enum.KeyCode.Escape] = true,
	[Enum.KeyCode.F] = true,
	[Enum.KeyCode.LeftShift] = true,
	[Enum.KeyCode.RightShift] = true,
}

local function keyLabel(name: any): string
	if type(name) ~= "string" or name == "" then
		return "--"
	end
	local mapped = KEY_LABELS[name]
	if mapped then
		return mapped
	end
	return name
end

local function targetName(target: string): string
	return TARGET_NAMES[target] or target
end

local function pingMilliseconds(): number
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
			local n = tonumber(value)
			if n then
				return math.max(0, math.floor(n + 0.5))
			end
		end
	end
	return 0
end

local function pingColor(ms: number): Color3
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

local function pingText(ms: number): string
	if ms <= 0 then
		return "-- ms"
	end
	return string.format("%d ms", ms)
end

local function formatReward(value: any): string
	local n = tonumber(value) or 0
	if math.abs(n) < 0.005 then
		n = 0
	end
	return string.format("%+.2f", n)
end

local function formatCount(value: any): string
	local n = tonumber(value) or 0
	if math.abs(n) >= 1000000 then
		return string.format("%.2fM", n / 1000000)
	end
	if math.abs(n) >= 10000 then
		return string.format("%.1fK", n / 1000)
	end
	return tostring(math.floor(n + 0.5))
end

local function roundValue(value: any): number
	local n = tonumber(value) or 0
	if n >= 0 then
		return math.floor(n + 0.5)
	end
	return -math.floor(-n + 0.5)
end

local function truncate(text: string, limit: number): string
	if #text <= limit then
		return text
	end
	return string.sub(text, 1, math.max(0, limit - 3)) .. "..."
end

local function new(className: string, props: any?, parent: Instance?): any
	local inst: any = Instance.new(className)
	local target = parent
	if props then
		local hasWeight = props.FontWeight ~= nil
		for k, v in pairs(props) do
			if k ~= "Parent" then
				if k == "Font" and type(v) == "string" then
					local font, weight = resolveFont(v)
					inst.Font = font
					if weight ~= nil and not hasWeight then
						pcall(function()
							inst.FontWeight = weight
						end)
					end
				else
					local ok = pcall(function()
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

local function rounded(inst: Instance, radius: number): any
	return new("UICorner", { CornerRadius = UDim.new(0, radius) }, inst)
end

local function stroke(inst: Instance, color: Color3, thickness: number?, transparency: number?): any
	return new("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = color,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
	}, inst)
end

local function paintGradient(inst: Instance, colorA: Color3, colorB: Color3, rotation: number?): any
	return new("UIGradient", {
		Color = ColorSequence.new(colorA, colorB),
		Rotation = rotation or 0,
	}, inst)
end

local function padding(inst: Instance, left: number, right: number, top: number?, bottom: number?): any
	return new("UIPadding", {
		PaddingLeft = UDim.new(0, left),
		PaddingRight = UDim.new(0, right),
		PaddingTop = UDim.new(0, top or 0),
		PaddingBottom = UDim.new(0, bottom or 0),
	}, inst)
end

local function makeLabel(props: any?): any
	local base: any = {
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

local function makeButton(props: any?): any
	local base: any = {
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

local function track(ctx: any, signal: any, callback: any): any
	local connection = signal:Connect(callback)
	ctx.connections[#ctx.connections + 1] = connection
	return connection
end

local function addRefresher(ctx: any, fn: any)
	ctx.refreshers[#ctx.refreshers + 1] = fn
end

local function addSheen(ctx: any, parent: Instance, zIndex: number, radius: number): any
	local sheen = new("Frame", {
		Name = "Sheen",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(1, 1),
		Size = UDim2.new(1, -2, 1, -2),
		ZIndex = zIndex,
	}, parent)
	rounded(sheen, math.max(1, radius - 2))
	local sheenGradient = new("UIGradient", {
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

local function makePanel(ctx: any, parent: Instance, x: number, y: number, w: number, h: number, opts: any?): any
	opts = opts or {}
	local tinted = opts.tinted == true
	local radius = opts.radius or 8
	local zIndex = opts.zIndex or 1
	local frame = new("Frame", {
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

local function addRail(parent: Instance, height: number): any
	local rail = new("Frame", {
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

local function addDivider(parent: Instance, x: number, y: number, w: number, color: Color3?): any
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

local function makeIcon(parent: Instance, x: number, y: number, size: number, text: string, accent: boolean, radius: number?): any
	local frame = new("Frame", {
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

local function attachPress(ctx: any, button: any): any
	local scale = new("UIScale", { Scale = 1 }, button)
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
local function makeSwitch(ctx: any, parent: Instance, x: number, y: number, opts: any?): any
	opts = opts or {}
	local w = opts.w or 68
	local h = opts.h or 32
	local knobSize = opts.knob or (h - 6)
	local offX = opts.offX or 3
	local onX = opts.onX or (w - knobSize - 3)
	local zIndex = opts.zIndex or 5
	local on = opts.on == true
	local hover = false

	local button = makeButton({
		Parent = parent,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = PAL.SurfaceHi,
		BackgroundTransparency = 0,
		ZIndex = zIndex,
		Text = "",
	})
	rounded(button, h / 2)
	local buttonStroke = stroke(button, PAL.Stroke, 1)
	local knob = new("Frame", {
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

	local function apply(animate: boolean)
		local bgColor = PAL.SurfaceHi
		local strokeColor = PAL.Stroke
		local knobColor = PAL.Muted
		if on then
			bgColor = hover and PAL.AccentHover or PAL.Accent
			strokeColor = hover and PAL.Text or PAL.AccentHover
			knobColor = PAL.Text
		else
			bgColor = hover and PAL.SurfaceTop or PAL.SurfaceHi
			strokeColor = hover and PAL.Muted or PAL.Stroke
			knobColor = PAL.Muted
		end
		local knobPos = UDim2.fromOffset(on and onX or offX, (h - knobSize) / 2)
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
			local nextValue = value == true
			if nextValue == on then
				return
			end
			on = nextValue
			apply(animate == true)
		end,
	}
end

local function makeMiniToggle(ctx: any, parent: Instance, x: number, y: number, width: number, text: string, subText: string?, getter: any, setter: any, opts: any?): any
	opts = opts or {}
	local compact = opts.compact == true
	local rootHeight = opts.height or (compact and 22 or 27)
	local root = new("Frame", {
		Name = opts.name or "MiniToggle",
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(width, rootHeight),
		ZIndex = 5,
	}, parent)

	local swW = opts.switchW or (compact and 40 or 44)
	local swH = opts.switchH or (compact and 20 or 22)
	local knob = opts.knob or (compact and 14 or 16)
	local sw = makeSwitch(ctx, root, 0, compact and 1 or 0, {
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

	local labelX = swW + 8
	local labelTop = compact and 2 or 0
	local labelButton = makeButton({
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

	local function toggleFromLabel()
		local nextValue = not (getter() == true)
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

	local function refresh()
		sw.set(getter() == true, false)
	end
	addRefresher(ctx, refresh)

	return { root = root, switch = sw, refresh = refresh }
end

local function makeSlider(ctx: any, parent: Instance, x: number, y: number, w: number, opts: any?): any
	opts = opts or {}
	local minValue = tonumber(opts.min) or 0
	local maxValue = tonumber(opts.max) or 1
	if maxValue <= minValue then
		maxValue = minValue + 1
	end
	local step = tonumber(opts.step) or ((maxValue - minValue) / 100)
	if step <= 0 then
		step = (maxValue - minValue) / 100
	end
	local labelH = opts.labelH or 12
	local height = opts.height or 28
	local stageH = opts.stageH or (height - labelH)
	local labelSize = opts.labelSize or 8
	local valueSize = opts.valueSize or 12
	local knobSize = opts.knob or 12
	local valueW = opts.valueW or 82

	local root = new("Frame", {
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
	local valueLabel = makeLabel({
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

	local stage = new("Frame", {
		Name = "Stage",
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, labelH),
		Size = UDim2.fromOffset(w, stageH),
		ZIndex = 6,
	}, root)
	local trackY = math.floor((stageH - 4) / 2)
	local trackBar = new("Frame", {
		Name = "Track",
		Active = false,
		BackgroundColor3 = PAL.SurfaceHi,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, trackY),
		Size = UDim2.fromOffset(w, 4),
		ZIndex = 6,
	}, stage)
	rounded(trackBar, 2)
	local fill = new("Frame", {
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
	local knob = new("Frame", {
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

	local hit = makeButton({
		Parent = stage,
		Position = UDim2.fromOffset(0, -2),
		Size = UDim2.fromOffset(w, stageH + 4),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 10,
	})

	local function clampValue(v: number): number
		return math.clamp(v, minValue, maxValue)
	end
	local function snap(v: number): number
		local snapped = math.floor((clampValue(v) - minValue) / step + 0.5) * step + minValue
		return clampValue(snapped)
	end
	local function formatValue(v: number): string
		if opts.format then
			return tostring(opts.format(v))
		end
		return tostring(v)
	end

	local value = snap(tonumber(opts.value) or minValue)
	local function paint()
		local fraction = (value - minValue) / (maxValue - minValue)
		fill.Size = UDim2.new(fraction, 0, 0, 4)
		knob.Position = UDim2.new(fraction, 0, 0.5, 0)
		valueLabel.Text = formatValue(value)
	end
	paint()

	local dragging = false
	local function setFromPointer(pointerX: number)
		local absX = hit.AbsolutePosition.X
		local absW = hit.AbsoluteSize.X
		if absW <= 0 then
			return
		end
		local fraction = math.clamp((pointerX - absX) / absW, 0, 1)
		local nextValue = snap(minValue + fraction * (maxValue - minValue))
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

	local function setValue(nextValue: any)
		local snapped = snap(tonumber(nextValue) or minValue)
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

local function makeChoiceChip(ctx: any, parent: Instance, x: number, y: number, w: number, h: number, text: string, getActive: any, onClick: any): any
	local hover = false
	local button = makeButton({
		Parent = parent,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = PAL.Raised,
		BackgroundTransparency = 0,
		Font = FONT_BOLD,
		Text = text,
		TextColor3 = PAL.Muted,
		TextSize = 9,
		ZIndex = 5,
	})
	rounded(button, 5)
	local buttonStroke = stroke(button, PAL.Stroke, 1)
	attachPress(ctx, button)

	local function paint()
		local active = getActive() == true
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

local function makeActionButton(ctx: any, parent: Instance, x: number, y: number, w: number, h: number, text: string, styleName: string, onClick: any, opts: any?): any
	opts = opts or {}
	local styles: any = {
		default = { bg = PAL.Raised, border = PAL.Stroke, text = PAL.Text, hoverBg = PAL.RaisedHover, hoverBorder = PAL.Muted, hoverText = PAL.Text },
		accent = { bg = PAL.AccentTint, border = PAL.AccentDeep, text = PAL.AccentSoft, hoverBg = PAL.AccentDeep, hoverBorder = PAL.Accent, hoverText = PAL.Text },
		primary = { bg = PAL.Accent, border = PAL.AccentHover, text = PAL.Text, hoverBg = PAL.AccentHover, hoverBorder = PAL.Text, hoverText = PAL.Text },
		danger = { bg = PAL.AccentTint, border = PAL.AccentDeep, text = PAL.AccentSoft, hoverBg = PAL.AccentDeep, hoverBorder = PAL.Accent, hoverText = PAL.Text },
		ghost = { bg = PAL.SurfaceHi, border = PAL.Stroke, text = PAL.Muted, hoverBg = PAL.RaisedHover, hoverBorder = PAL.Muted, hoverText = PAL.Text },
	}
	local style = styles[styleName] or styles.default
	local hover = false
	local button = makeButton({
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
	local buttonStroke = stroke(button, style.border, 1)
	local label = makeLabel({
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

	local function paint(animate: boolean)
		local bg = hover and style.hoverBg or style.bg
		local border = hover and style.hoverBorder or style.border
		local txt = hover and style.hoverText or style.text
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

local function makeKeybindButton(ctx: any, parent: Instance, x: number, y: number, w: number, h: number, opts: any): any
	opts = opts or {}
	local fontSize = opts.fontSize or 16
	local hover = false
	local button = makeButton({
		Parent = parent,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = PAL.Raised,
		BackgroundTransparency = 0,
		ZIndex = 5,
		Text = "",
	})
	rounded(button, 6)
	local buttonStroke = stroke(button, PAL.Stroke, 1)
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
	local label = makeLabel({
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

	local function refresh()
		local state = "idle"
		if opts.getState then
			state = opts.getState()
		end
		local capturing = state == "capturing"
		local active = state == "active" or state == "on"
		local text = opts.getText and opts.getText() or "--"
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

local function notify(ctx: any, message: string, color: Color3?)
	if not ctx.toastLabel or ctx.destroyed then
		return
	end
	ctx.toastLabel.Text = message
	ctx.toastLabel.TextColor3 = color or PAL.AccentSoft
	ctx.toastLabel.Visible = true
	ctx.toastExpires = os.clock() + 2.4
end

local function finishCapture(ctx: any)
	if ctx.captureTarget ~= nil then
		ctx.captureTarget = nil
		ctx.captureLockUntil = os.clock() + 0.35
	end
end

local function cancelCapture(ctx: any)
	finishCapture(ctx)
end

local function toggleCapture(ctx: any, target: string)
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

local function validateCapture(ctx: any, target: string, key: any): (boolean, string?)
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

local function handleCaptureInput(ctx: any, inputObject: any): boolean
	local target = ctx.captureTarget
	if target == nil then
		return false
	end
	if inputObject.UserInputType ~= Enum.UserInputType.Keyboard then
		return true
	end
	if UserInputService:GetFocusedTextBox() then
		return true
	end
	local key = inputObject.KeyCode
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

local function pageHeader(ctx: any, page: Instance, index: string, title: string, subtitle: string)
	local tick = new("Frame", {
		Name = "Tick",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(24, 18),
		Size = UDim2.fromOffset(3, 38),
		ZIndex = 4,
	}, page)
	rounded(tick, 1)
	paintGradient(tick, PAL.AccentHover, PAL.AccentDeep, 90)
	makeLabel({
		Parent = page,
		Position = UDim2.fromOffset(40, 8),
		Size = UDim2.fromOffset(440, 12),
		Font = FONT_BOLD,
		Text = index .. "  " .. subtitle,
		TextColor3 = PAL.AccentSoft,
		TextSize = 9,
		ZIndex = 5,
	})
	makeLabel({
		Parent = page,
		Position = UDim2.fromOffset(40, 17),
		Size = UDim2.fromOffset(400, 42),
		Font = FONT_HEAD,
		Text = title,
		TextColor3 = PAL.Text,
		TextSize = 32,
		ZIndex = 5,
	})
	local rule = new("Frame", {
		Name = "Rule",
		Active = false,
		BackgroundColor3 = PAL.Edge,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(24, 68),
		Size = UDim2.fromOffset(640, 1),
		ZIndex = 4,
	}, page)
	new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, rule)
end

local function makePage(ctx: any, id: string): any
	local page = new("Frame", {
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
local function readBrainStats(ctx: any): any
	if ctx.api and ctx.api.brain and type(ctx.api.brain.getStats) == "function" then
		local ok, res = pcall(ctx.api.brain.getStats)
		if ok and type(res) == "table" then
			return res
		end
	end
	return {}
end

local function makeStatRow(parent: Instance, y: number, text: string, valueX: number, valueW: number, valueSize: number?, captionX: number?, captionW: number?): any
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

local function executorGlobal(name: string): any
	local globalTable: any = _G
	local direct = globalTable[name]
	if direct ~= nil then
		return direct
	end
	local sharedTable: any = shared
	local sharedValue = sharedTable[name]
	if sharedValue ~= nil then
		return sharedValue
	end
	local getgenvRaw = rawget(_G, "getgenv")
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

local function encodeQueryValue(text: any): string
	local ok, encoded = pcall(function()
		return HttpService:UrlEncode(tostring(text))
	end)
	if ok and type(encoded) == "string" then
		return encoded
	end
	return tostring(text)
end

local function httpGetText(url: string): string?
	local requestFn = executorGlobal("request")
	if type(requestFn) == "function" then
		local ok, response = pcall(requestFn, { Url = url, Method = "GET" })
		if ok and type(response) == "table" then
			local data: any = response
			local body = data.Body or data.body
			if type(body) == "string" and #body > 0 then
				return body
			end
		end
	end
	local httpRequestFn = executorGlobal("http_request")
	if type(httpRequestFn) == "function" then
		local ok, response = pcall(httpRequestFn, { Url = url, Method = "GET" })
		if ok and type(response) == "table" then
			local data: any = response
			local body = data.Body or data.body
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

local function decodeJsonText(text: string?): any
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

local function serverListFromText(decoded: any): any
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

local function regionFromServerEntry(entry: any): (string?, string?)
	if type(entry) ~= "table" then
		return nil, nil
	end
	local data: any = entry
	local city = data.city
	local countryCode = data.region_code or data.country_code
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

local function jobIdFromEntry(entry: any): string?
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
		local value = data[key]
		if type(value) == "string" and #value > 8 then
			return value
		end
	end
	if type(data.server) == "table" then
		return jobIdFromEntry(data.server)
	end
	return nil
end

local function findHopCandidate(): (string?, string?)
	local placeId = tostring(game.PlaceId)
	local currentJob = game.JobId
	if type(currentJob) ~= "string" or #currentJob == 0 then
		return nil, "No live server"
	end
	local detailsUrl = "https://apis.rovalra.com/v1/servers/details?place_id=" .. placeId .. "&server_ids=" .. encodeQueryValue(currentJob)
	local details = decodeJsonText(httpGetText(detailsUrl))
	local detailsList = serverListFromText(details)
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
		local regionUrl = "https://apis.rovalra.com/v1/servers/region?place_id=" .. placeId .. "&limit=100&city=" .. encodeQueryValue(city)
		if countryCode ~= nil and #countryCode == 2 then
			regionUrl = regionUrl .. "&country=" .. encodeQueryValue(countryCode)
		end
		regionUrl = regionUrl .. "&cursor=0"
		local regionList = serverListFromText(decodeJsonText(httpGetText(regionUrl)))
		if type(regionList) == "table" then
			local list: any = regionList
			for _, entry in ipairs(list) do
				local id = jobIdFromEntry(entry)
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
	local publicUrl = "https://games.roblox.com/v1/games/" .. placeId .. "/servers/Public?limit=100&sortOrder=Asc&excludeFullGames=true"
	local publicList = serverListFromText(decodeJsonText(httpGetText(publicUrl)))
	if type(publicList) == "table" then
		local list: any = publicList
		for _, entry in ipairs(list) do
			local id = jobIdFromEntry(entry)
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

local function rejoinCurrentServer(): (boolean, string)
	local jobId = game.JobId
	if type(jobId) ~= "string" or #jobId == 0 then
		return false, "No live server"
	end
	local ok = pcall(function()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, jobId, LocalPlayer)
	end)
	if not ok then
		return false, "Rejoin failed"
	end
	return true, "Rejoining current server"
end

local function hopToFreshServer(): (boolean, string)
	local okFind, candidate, info = pcall(findHopCandidate)
	if not okFind then
		return false, "Region lookup failed"
	end
	if type(candidate) ~= "string" or #candidate == 0 then
		return false, tostring(info or "No servers found")
	end
	local regionText = type(info) == "string" and info or "public"
	local okTeleport = pcall(function()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, candidate, LocalPlayer)
	end)
	if not okTeleport then
		return false, "Hop failed"
	end
	return true, "Hopping to " .. regionText
end

local function buildHome(ctx: any, page: any)
	local config = ctx.config
	pageHeader(ctx, page, "01", "HOME", "OVERVIEW")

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
	local playerCountLabel = makeLabel({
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

	local banner = makePanel(ctx, page, 24, 82, 640, 150, { tinted = true, radius = 9 })
	addRail(banner, 150)

	local eyebrow = new("Frame", {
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
	local metricDefs = {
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
	local metricValues = {}
	for metricIndex, metric in ipairs(metricDefs) do
		local metricY = 34 + (metricIndex - 1) * 28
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
	local profilePingLabel = makeLabel({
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
	local heroTitle = makeLabel({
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
	local flashRule = new("Frame", {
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
	local stateChip = new("Frame", {
		Name = "StateChip",
		Active = false,
		BackgroundColor3 = PAL.BaseDeep,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(20, 124),
		Size = UDim2.fromOffset(216, 20),
		ZIndex = 4,
	}, banner)
	rounded(stateChip, 5)
	local stateChipStroke = stroke(stateChip, PAL.StrokeSoft, 1)
	local stateDot = new("Frame", {
		Name = "Dot",
		Active = false,
		BackgroundColor3 = PAL.Dim,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(9, 7),
		Size = UDim2.fromOffset(6, 6),
		ZIndex = 5,
	}, stateChip)
	rounded(stateDot, 3)
	local stateLabel = makeLabel({
		Parent = stateChip,
		Position = UDim2.fromOffset(22, 4),
		Size = UDim2.fromOffset(188, 12),
		Font = FONT_BOLD,
		Text = "AUTO FIGHT : OFF",
		TextColor3 = PAL.Muted,
		TextSize = 9,
		ZIndex = 5,
	})

	local serverCard = makePanel(ctx, page, 24, 248, 392, 126, { radius = 8 })
	makeLabel({ Parent = serverCard, Position = UDim2.fromOffset(16, 13), Size = UDim2.fromOffset(20, 16), Font = FONT_HEAD, Text = "01", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = serverCard, Position = UDim2.fromOffset(39, 9), Size = UDim2.fromOffset(200, 22), Font = FONT_HEAD, Text = "SERVER CONTROL", TextColor3 = PAL.Text, TextSize = 17, ZIndex = 5 })
	makeLabel({ Parent = serverCard, Position = UDim2.fromOffset(286, 15), Size = UDim2.fromOffset(90, 11), Font = FONT_BOLD, Text = "SHORTCUTS", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(serverCard, 16, 38, 360)

	local function makeCommandRow(x: number, y: number, w: number, title: string, sub: string, onClick: any): any
		local button = makeButton({
			Parent = serverCard,
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(w, 34),
			BackgroundColor3 = PAL.Raised,
			BackgroundTransparency = 0,
			ZIndex = 5,
		})
		rounded(button, 6)
		local buttonStroke = stroke(button, PAL.StrokeSoft, 1)
		makeLabel({ Parent = button, Position = UDim2.fromOffset(14, 4), Size = UDim2.fromOffset(260, 13), Font = FONT_BOLD, Text = title, TextColor3 = PAL.Text, TextSize = 10, ZIndex = 6 })
		makeLabel({ Parent = button, Position = UDim2.fromOffset(14, 17), Size = UDim2.fromOffset(260, 12), Font = FONT_BODY, Text = sub, TextColor3 = PAL.Dim, TextSize = 9, ZIndex = 6 })
		local arrow = makeLabel({ Parent = button, Position = UDim2.fromOffset(w - 28, 7), Size = UDim2.fromOffset(16, 18), Font = FONT_HEAD, Text = ">", TextColor3 = PAL.Dim, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 })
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

	local rejoinButton = makeCommandRow(16, 46, 360, "REJOIN SERVER", "Reset session state", function()
		local ok, message = rejoinCurrentServer()
		if ok then
			notify(ctx, message, PAL.AccentSoft)
		else
			notify(ctx, message, PAL.Ember)
		end
	end)
	local hopButton = makeCommandRow(16, 84, 360, "SERVER HOP", "Move to a fresh server", function()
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

	local liveCard = makePanel(ctx, page, 432, 248, 232, 126, { radius = 8 })
	local liveRing = new("Frame", {
		Name = "LiveRing",
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(13, 50),
		Size = UDim2.fromOffset(13, 13),
		ZIndex = 5,
	}, liveCard)
	rounded(liveRing, 7)
	local liveRingStroke = stroke(liveRing, PAL.AccentDeep, 1, 0.45)
	makeLabel({ Parent = liveCard, Position = UDim2.fromOffset(14, 13), Size = UDim2.fromOffset(20, 16), Font = FONT_HEAD, Text = "02", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = liveCard, Position = UDim2.fromOffset(38, 10), Size = UDim2.fromOffset(170, 20), Font = FONT_HEAD, Text = "LIVE STATUS", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	addDivider(liveCard, 14, 38, 204)
	local liveDot = new("Frame", {
		Name = "LiveDot",
		Active = false,
		BackgroundColor3 = PAL.Dim,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(16, 53),
		Size = UDim2.fromOffset(7, 7),
		ZIndex = 5,
	}, liveCard)
	rounded(liveDot, 4)
	local liveStatusLabel = makeLabel({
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
	local liveEcho = makeLabel({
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

	local creditsCard = makePanel(ctx, page, 24, 386, 640, 146, { radius = 8 })
	makeLabel({ Parent = creditsCard, Position = UDim2.fromOffset(16, 12), Size = UDim2.fromOffset(20, 16), Font = FONT_HEAD, Text = "03", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = creditsCard, Position = UDim2.fromOffset(38, 9), Size = UDim2.fromOffset(180, 22), Font = FONT_HEAD, Text = "CREDITS", TextColor3 = PAL.Text, TextSize = 17, ZIndex = 5 })
	makeLabel({ Parent = creditsCard, Position = UDim2.fromOffset(400, 15), Size = UDim2.fromOffset(224, 12), Font = FONT_BOLD, Text = "CONTRIBUTORS", TextColor3 = PAL.Dim, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(creditsCard, 16, 36, 608)

	local credits = {
		{ role = "OWNER", name = "@amysteryman765", sub = "Creator", initial = "A", tint = Color3.fromRGB(255, 70, 86) },
		{ role = "HELPER", name = "DeepSeek V4.1", sub = "Script helper", initial = "D", tint = Color3.fromRGB(108, 132, 244) },
		{ role = "TESTER", name = "@drunkborne", sub = "Testing", initial = "T", tint = Color3.fromRGB(224, 158, 82) },
		{ role = "MIT", name = "Ayer @aristooey", sub = "Auto Block: Original work by Ayer (@aristooey)", initial = "M", tint = Color3.fromRGB(70, 184, 154) },
	}
	for creditIndex, info in ipairs(credits) do
		local column = (creditIndex - 1) % 2
		local row = math.floor((creditIndex - 1) / 2)
		local x = 16 + column * 308
		local y = 44 + row * 46
		local avatar = new("Frame", {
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
		local fightOn = config.Fights.Enabled == true
		local blockOn = config.AutoBlock.Enabled == true
		local trainingOn = config.Brain.Training == true
		local brain = readBrainStats(ctx)

		local playerCount = 0
		local okPlayers, list = pcall(function()
			return Players:GetPlayers()
		end)
		if okPlayers and type(list) == "table" then
			playerCount = #list
		end
		local maxPlayers = Players.MaxPlayers
		if not maxPlayers or maxPlayers <= 0 then
			maxPlayers = 15
		end
		playerCountLabel.Text = string.format("<font color=\"rgb(242,239,235)\">%d</font><font color=\"rgb(118,122,138)\"> / %d</font>", playerCount, maxPlayers)

		for metricIndex, metric in ipairs(metricDefs) do
			metricValues[metricIndex].Text = metric.get()
		end
		local ms = pingMilliseconds()
		profilePingLabel.Text = pingText(ms)
		profilePingLabel.TextColor3 = pingColor(ms)

		stateLabel.Text = fightOn and "AUTO FIGHT : ON" or "AUTO FIGHT : OFF"
		stateLabel.TextColor3 = fightOn and PAL.Text or PAL.Muted
		stateDot.BackgroundColor3 = fightOn and PAL.Accent or PAL.Dim
		stateChipStroke.Color = fightOn and Color3.fromRGB(120, 34, 46) or PAL.StrokeSoft

		local targetMode = config.Fights.TargetMode == "Target" and "Target" or "Auto"
		local statusText = "Ready"
		local statusColor = PAL.Text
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

		local targetNameText = tostring(brain.target or "none")
		local planText = tostring(brain.activePlan or "none")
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

local function buildMain(ctx: any, page: any)
	local config = ctx.config
	pageHeader(ctx, page, "02", "MAIN", "AUTO FIGHT")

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
	local headerState = makeLabel({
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

	local masterCard = makePanel(ctx, page, 24, 82, 640, 74, { tinted = true, radius = 9 })
	addRail(masterCard, 74)
	makeIcon(masterCard, 16, 17, 40, "AF", true, 8)
	makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(68, 8), Size = UDim2.fromOffset(220, 26), Font = FONT_HEAD, Text = "AUTO FIGHT", TextColor3 = PAL.Text, TextSize = 20, ZIndex = 5 })
	makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(68, 34), Size = UDim2.fromOffset(320, 14), Font = FONT_BODY, Text = "Runs the fight brain and humanized auto block together.", TextColor3 = PAL.Muted, TextSize = 9, ZIndex = 5 })
	makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(386, 31), Size = UDim2.fromOffset(42, 11), Font = FONT_BOLD, Text = "HOTKEY", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })
	local keyBadge = new("Frame", { Name = "KeyBadge", Active = false, BackgroundColor3 = PAL.BaseDeep, BorderSizePixel = 0, Position = UDim2.fromOffset(430, 24), Size = UDim2.fromOffset(46, 22), ZIndex = 5 }, masterCard)
	rounded(keyBadge, 4)
	stroke(keyBadge, PAL.StrokeSoft, 1)
	local keyBadgeLabel = makeLabel({ Parent = keyBadge, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromScale(1, 1), Font = FONT_HEAD, Text = "E", TextColor3 = PAL.AccentSoft, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 6 })
	local masterState = makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(514, 25), Size = UDim2.fromOffset(34, 22), Font = FONT_HEAD, Text = "OFF", TextColor3 = PAL.Muted, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local masterSwitch = makeSwitch(ctx, masterCard, 556, 21, {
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

	local openSelector = function() end
	local closeSelector = function() end
	local selectTarget = function(_key: string, _label: string) end

	local targetCard = makePanel(ctx, page, 24, 164, 640, 180, { radius = 8 })
	makeLabel({ Parent = targetCard, Position = UDim2.fromOffset(16, 9), Size = UDim2.fromOffset(240, 22), Font = FONT_HEAD, Text = "TARGET SELECTOR", TextColor3 = PAL.Text, TextSize = 17, ZIndex = 5 })
	makeLabel({ Parent = targetCard, Position = UDim2.fromOffset(440, 15), Size = UDim2.fromOffset(184, 11), Font = FONT_BOLD, Text = "AUTO OR LOCKED", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(targetCard, 16, 36, 608)

	makeLabel({ Parent = targetCard, Position = UDim2.fromOffset(16, 45), Size = UDim2.fromOffset(140, 11), Font = FONT_BOLD, Text = "CURRENT TARGET", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })
	local modeChip = new("Frame", {
		Name = "ModeChip",
		Active = false,
		BackgroundColor3 = PAL.AccentTint,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(500, 45),
		Size = UDim2.fromOffset(124, 22),
		ZIndex = 5,
	}, targetCard)
	rounded(modeChip, 5)
	local modeChipStroke = stroke(modeChip, PAL.AccentDeep, 1)
	local modeChipLabel = makeLabel({ Parent = modeChip, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromScale(1, 1), Font = FONT_BOLD, Text = "AUTO", TextColor3 = PAL.AccentSoft, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 6 })
	local currentTargetLabel = makeLabel({ Parent = targetCard, Position = UDim2.fromOffset(16, 58), Size = UDim2.fromOffset(470, 26), Font = FONT_HEAD, Text = "Nearest Enemy", TextColor3 = PAL.Text, TextSize = 19, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 })
	local currentTargetSub = makeLabel({ Parent = targetCard, Position = UDim2.fromOffset(16, 86), Size = UDim2.fromOffset(608, 13), Font = FONT_BODY, Text = "", TextColor3 = PAL.Muted, TextSize = 9, ZIndex = 5 })
	makeLabel({ Parent = targetCard, Position = UDim2.fromOffset(16, 108), Size = UDim2.fromOffset(300, 11), Font = FONT_BOLD, Text = "SELECT A TARGET", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })

	local selectorButton = makeActionButton(ctx, targetCard, 16, 124, 300, 42, "TARGET SELECTOR", "accent", function()
		openSelector()
	end, { fontSize = 11 })
	local autoButton = makeActionButton(ctx, targetCard, 328, 124, 296, 42, "AUTO", "default", function()
		if type(ctx.api.setTargetMode) == "function" then
			pcall(ctx.api.setTargetMode, "Auto")
		end
		closeSelector()
		if ctx.refreshAll then
			ctx.refreshAll()
		end
	end, { fontSize = 11 })

	local statusCard = makePanel(ctx, page, 24, 358, 640, 92, { radius = 8 })
	makeLabel({ Parent = statusCard, Position = UDim2.fromOffset(16, 9), Size = UDim2.fromOffset(180, 20), Font = FONT_HEAD, Text = "TARGET STATUS", TextColor3 = PAL.Text, TextSize = 15, ZIndex = 5 })
	makeLabel({ Parent = statusCard, Position = UDim2.fromOffset(480, 14), Size = UDim2.fromOffset(144, 11), Font = FONT_BOLD, Text = "READ ONLY", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(statusCard, 16, 34, 608)
	local statusModeValue = makeStatRow(statusCard, 44, "MODE", 104, 140, 11, 16, 80)
	local statusEnemiesValue = makeStatRow(statusCard, 66, "ENEMIES", 104, 140, 11, 16, 80)
	local statusTargetValue = makeStatRow(statusCard, 44, "TARGET", 370, 254, 11, 264, 96)
	local statusPlanValue = makeStatRow(statusCard, 66, "ACTIVE PLAN", 370, 254, 11, 264, 96)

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

	local modal = new("Frame", {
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
	local modalPanel = new("Frame", {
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

	local listFrame = new("ScrollingFrame", {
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
	local emptyLabel = makeLabel({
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

	local selectorOpen = false
	local rowCache = {}

	local function paintRow(row: any, hover: boolean)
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

	local function makeRow(key: string)
		local button = makeButton({
			Parent = listFrame,
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromOffset(512, 48),
			BackgroundColor3 = PAL.Raised,
			BackgroundTransparency = 0,
			ZIndex = 45,
		})
		rounded(button, 6)
		local buttonStroke = stroke(button, PAL.StrokeSoft, 1)
		local avatar = new("Frame", {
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
		local initialLabel = makeLabel({ Parent = avatar, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromScale(1, 1), Font = FONT_HEAD, Text = "?", TextColor3 = PAL.AccentSoft, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 47 })
		local nameLabel = makeLabel({ Parent = button, Position = UDim2.fromOffset(52, 7), Size = UDim2.fromOffset(330, 18), Font = FONT_BOLD, Text = "", TextColor3 = PAL.Text, TextSize = 12, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 46 })
		local subLabel = makeLabel({ Parent = button, Position = UDim2.fromOffset(52, 26), Size = UDim2.fromOffset(380, 13), Font = FONT_BODY, Text = "", TextColor3 = PAL.Muted, TextSize = 9, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 46 })
		local tagLabel = makeLabel({ Parent = button, Position = UDim2.fromOffset(420, 16), Size = UDim2.fromOffset(78, 14), Font = FONT_HEAD, Text = "", TextColor3 = PAL.Muted, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 46 })
		local row: any = {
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
		local fightOn = config.Fights.Enabled == true
		local trainingOn = config.Brain.Training == true
		local locked = config.Fights.TargetMode == "Target"
		local brain = readBrainStats(ctx)

		masterSwitch.set(fightOn, false)
		masterState.Text = fightOn and "ON" or "OFF"
		masterState.TextColor3 = fightOn and PAL.AccentSoft or PAL.Muted
		keyBadgeLabel.Text = keyLabel(config.Keys.Toggle)
		headerState.Text = fightOn and (trainingOn and "TRAINING" or (locked and "LOCKED" or "ARMED")) or "OFFLINE"
		headerState.TextColor3 = fightOn and (trainingOn and PAL.Success or PAL.AccentSoft) or PAL.Dim

		if locked then
			local label = tostring(config.Fights.TargetLabel or "")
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
			local liveTarget = tostring(brain.target or "none")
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
		local enemies = tonumber(brain.enemies) or 0
		statusEnemiesValue.Text = enemies == 1 and "1 enemy" or string.format("%d enemies", enemies)
		statusEnemiesValue.TextColor3 = enemies > 0 and PAL.Text or PAL.Dim
		local shownTarget = tostring(brain.target or "none")
		if shownTarget == "" or shownTarget == "none" then
			if locked and tostring(config.Fights.TargetLabel or "") ~= "" then
				shownTarget = "waiting for " .. tostring(config.Fights.TargetLabel)
			else
				shownTarget = "--"
			end
		end
		statusTargetValue.Text = shownTarget
		statusTargetValue.TextColor3 = shownTarget == "--" and PAL.Dim or PAL.Text
		local planText = tostring(brain.activePlan or "none")
		if planText == "" or planText == "none" then
			statusPlanValue.Text = "--"
			statusPlanValue.TextColor3 = PAL.Dim
		else
			statusPlanValue.Text = planText
			statusPlanValue.TextColor3 = PAL.AccentSoft
		end

		modal.Visible = selectorOpen
		if selectorOpen then
			local roster = {}
			if ctx.api and ctx.api.world and type(ctx.api.world.roster) == "function" then
				local okRoster, result = pcall(ctx.api.world.roster)
				if okRoster and type(result) == "table" then
					roster = result
				end
			end
			local seenKeys = {}
			local selectableCount = 0
			local index = 0
			for _, entry in ipairs(roster) do
				local entryType = type(entry)
				if entryType == "table" then
					local key = tostring(entry.key or "")
					if key ~= "" and not seenKeys[key] then
						seenKeys[key] = true
						local row = rowCache[key]
						if row == nil then
							row = makeRow(key)
							rowCache[key] = row
						end
						local kind = tostring(entry.kind or "player")
						local label = tostring(entry.label or "Unknown")
						local selectable = kind ~= "self"
						local active = locked and tostring(config.Fights.TargetKey or "") == key
						local alive = entry.alive == true
						local health = tonumber(entry.health) or 0
						local maxHealth = tonumber(entry.maxHealth) or 0
						local distance = tonumber(entry.distance) or 0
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

local function saveBrainFromGui(ctx: any)
	local saved = false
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

local function formatSeconds(v: number): string
	return string.format("%.2fs", v)
end

local function formatMillis(v: number): string
	return string.format("%.3fs", v)
end

local function formatPct(v: number): string
	return string.format("%d%%", math.floor(v * 100 + 0.5))
end

local function buildBlockHumanLeft(ctx: any, card: any, config: any)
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

local function buildBlockHumanRight(ctx: any, card: any, config: any)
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

local function buildBlockHumanCard(ctx: any, page: any, config: any): any
	local humanCard = makePanel(ctx, page, 24, 390, 640, 140, { radius = 8 })
	makeLabel({ Parent = humanCard, Position = UDim2.fromOffset(16, 9), Size = UDim2.fromOffset(180, 22), Font = FONT_HEAD, Text = "HUMANIZATION", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	local defaultsButton = makeActionButton(ctx, humanCard, 438, 7, 74, 22, "DEFAULTS", "default", function()
		local defaults = SSF.Defaults and SSF.Defaults.AutoBlock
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
	local humanSwitch = makeSwitch(ctx, humanCard, 580, 7, {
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

local function buildBlock(ctx: any, page: any)
	local config = ctx.config
	pageHeader(ctx, page, "03", "BLOCK", "HUMANIZED AUTO BLOCK")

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
	local headerState = makeLabel({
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

	local masterCard = makePanel(ctx, page, 24, 82, 640, 70, { tinted = true, radius = 9 })
	addRail(masterCard, 70)
	makeIcon(masterCard, 16, 16, 38, "AB", false, 8)
	makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(68, 8), Size = UDim2.fromOffset(300, 26), Font = FONT_HEAD, Text = "AUTO BLOCK MASTER", TextColor3 = PAL.Text, TextSize = 20, ZIndex = 5 })
	makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(68, 34), Size = UDim2.fromOffset(310, 14), Font = FONT_BODY, Text = "Humanized reactions adapted from Ayer's M1AutoBlock.", TextColor3 = PAL.Muted, TextSize = 9, ZIndex = 5 })
	makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(386, 29), Size = UDim2.fromOffset(42, 11), Font = FONT_BOLD, Text = "HOTKEY", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })
	local keyBadge = new("Frame", { Name = "KeyBadge", Active = false, BackgroundColor3 = PAL.BaseDeep, BorderSizePixel = 0, Position = UDim2.fromOffset(430, 23), Size = UDim2.fromOffset(46, 22), ZIndex = 5 }, masterCard)
	rounded(keyBadge, 4)
	stroke(keyBadge, PAL.StrokeSoft, 1)
	local keyBadgeLabel = makeLabel({ Parent = keyBadge, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromScale(1, 1), Font = FONT_HEAD, Text = "B", TextColor3 = PAL.AccentSoft, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 6 })
	local masterState = makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(514, 23), Size = UDim2.fromOffset(34, 22), Font = FONT_HEAD, Text = "OFF", TextColor3 = PAL.Muted, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local masterSwitch = makeSwitch(ctx, masterCard, 556, 19, {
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

	local triggerCard = makePanel(ctx, page, 24, 160, 640, 102, { radius = 8 })
	makeLabel({ Parent = triggerCard, Position = UDim2.fromOffset(16, 9), Size = UDim2.fromOffset(200, 22), Font = FONT_HEAD, Text = "BLOCK TRIGGERS", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	makeLabel({ Parent = triggerCard, Position = UDim2.fromOffset(440, 15), Size = UDim2.fromOffset(184, 11), Font = FONT_BOLD, Text = "WHAT TO REACT TO", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(triggerCard, 16, 34, 608)
	local triggers = {
		{ field = "blockM1", label = "M1 PUNCHES" },
		{ field = "blockDash", label = "DASH ATTACKS" },
		{ field = "blockConsecutivePunches", label = "CONSECUTIVE PUNCHES" },
		{ field = "blockLethalWhirlwindStream", label = "WHIRLWIND STREAM" },
		{ field = "blockBindingCloth", label = "BINDING CLOTH" },
	}
	for index, item in ipairs(triggers) do
		local fieldName: string = item.field
		local column = (index - 1) % 3
		local row = math.floor((index - 1) / 3)
		local cellX = 16 + column * 204
		local cellY = 43 + row * 29
		makeMiniToggle(ctx, triggerCard, cellX, cellY, 192, item.label, nil, function()
			return config.AutoBlock[fieldName] == true
		end, function(on: boolean)
			config.AutoBlock[fieldName] = on == true
		end, { compact = true, labelSize = 9 })
	end

	local behaviorCard = makePanel(ctx, page, 24, 270, 640, 112, { radius = 8 })
	makeLabel({ Parent = behaviorCard, Position = UDim2.fromOffset(16, 9), Size = UDim2.fromOffset(200, 22), Font = FONT_HEAD, Text = "BEHAVIOR", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	makeLabel({ Parent = behaviorCard, Position = UDim2.fromOffset(440, 15), Size = UDim2.fromOffset(184, 11), Font = FONT_BOLD, Text = "DEFENSE LOGIC", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(behaviorCard, 16, 34, 608)
	local behaviorToggles = {
		{ field = "facingCheck", label = "FACING CHECK", sub = "Front arc only" },
		{ field = "autoM1", label = "COUNTER M1", sub = "Reply after block" },
		{ field = "rotate", label = "AUTO ROTATE", sub = "Face the attacker" },
	}
	for index, item in ipairs(behaviorToggles) do
		local fieldName: string = item.field
		local cellX = 16 + (index - 1) * 204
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

	local humanSwitch = buildBlockHumanCard(ctx, page, config)

	addRefresher(ctx, function()
		local autoOn = config.AutoBlock.Enabled == true
		masterSwitch.set(autoOn, false)
		masterState.Text = autoOn and "ON" or "OFF"
		masterState.TextColor3 = autoOn and PAL.AccentSoft or PAL.Muted
		keyBadgeLabel.Text = keyLabel(config.Keys.AutoBlock)
		headerState.Text = autoOn and "ACTIVE" or "OFFLINE"
		headerState.TextColor3 = autoOn and PAL.AccentSoft or PAL.Dim
		humanSwitch.set(config.AutoBlock.Humanize == true, false)
	end)
end
local function buildBrain(ctx: any, page: any)
	local config = ctx.config
	pageHeader(ctx, page, "04", "BRAIN", "SELF-LEARNING FIGHT PLANNER")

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
	local headerState = makeLabel({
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

	local trainingCard = makePanel(ctx, page, 24, 82, 640, 78, { tinted = true, radius = 9 })
	addRail(trainingCard, 78)
	makeIcon(trainingCard, 16, 19, 40, "BR", true, 8)
	makeLabel({ Parent = trainingCard, Position = UDim2.fromOffset(68, 9), Size = UDim2.fromOffset(228, 26), Font = FONT_HEAD, Text = "TRAINING MODE", TextColor3 = PAL.Text, TextSize = 20, ZIndex = 5 })
	makeLabel({ Parent = trainingCard, Position = UDim2.fromOffset(68, 34), Size = UDim2.fromOffset(214, 34), Font = FONT_BODY, Text = "ON updates plan values after every fight. OFF freezes learning.", TextColor3 = PAL.Muted, TextSize = 9, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 5 })
	local trainingState = makeLabel({ Parent = trainingCard, Position = UDim2.fromOffset(190, 25), Size = UDim2.fromOffset(46, 22), Font = FONT_HEAD, Text = "OFF", TextColor3 = PAL.Muted, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local trainingSwitch = makeSwitch(ctx, trainingCard, 242, 23, {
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
	makeLabel({ Parent = trainingCard, Position = UDim2.fromOffset(388, 9), Size = UDim2.fromOffset(200, 26), Font = FONT_HEAD, Text = "LEARN FROM ME", TextColor3 = PAL.Text, TextSize = 20, ZIndex = 5 })
	makeLabel({ Parent = trainingCard, Position = UDim2.fromOffset(388, 34), Size = UDim2.fromOffset(214, 34), Font = FONT_BODY, Text = "ON records your manual inputs and mines combo rhythms to bias the brain.", TextColor3 = PAL.Muted, TextSize = 9, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 5 })
	local recState = makeLabel({ Parent = trainingCard, Position = UDim2.fromOffset(510, 25), Size = UDim2.fromOffset(46, 22), Font = FONT_HEAD, Text = "OFF", TextColor3 = PAL.Muted, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local recSwitch = makeSwitch(ctx, trainingCard, 562, 23, {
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

	local tuneCard = makePanel(ctx, page, 24, 168, 640, 110, { radius = 8 })
	makeLabel({ Parent = tuneCard, Position = UDim2.fromOffset(16, 9), Size = UDim2.fromOffset(220, 22), Font = FONT_HEAD, Text = "LEARNING TUNING", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	makeLabel({ Parent = tuneCard, Position = UDim2.fromOffset(480, 15), Size = UDim2.fromOffset(144, 11), Font = FONT_BOLD, Text = "CONFIG.BRAIN", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(tuneCard, 16, 34, 608)

	local tuneColumns = {
		{ field = "LearningRate", label = "LEARNING RATE", min = 0.05, max = 0.9, step = 0.05, format = "%.2f" },
		{ field = "Exploration", label = "EXPLORATION", min = 0, max = 0.3, step = 0.01, format = "%.2f" },
		{ field = "APMLimit", label = "APM LIMIT", min = 60, max = 600, step = 10, format = "%.0f" },
		{ field = "SaveEvery", label = "SAVE EVERY", min = 5, max = 100, step = 1, format = "%.0f" },
	}
	for index, item in ipairs(tuneColumns) do
		local fieldName: string = item.field
		local pattern: string = item.format
		makeSlider(ctx, tuneCard, 16 + (index - 1) * 156, 42, 140, {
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
	makeLabel({ Parent = tuneCard, Position = UDim2.fromOffset(16, 82), Size = UDim2.fromOffset(608, 12), Font = FONT_BODY, Text = "Learning rate scales value updates. Exploration adds controlled variety. APM limit caps humanized actions per minute.", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })

	local statsCard = makePanel(ctx, page, 24, 286, 252, 188, { radius = 8 })
	makeLabel({ Parent = statsCard, Position = UDim2.fromOffset(14, 10), Size = UDim2.fromOffset(22, 16), Font = FONT_HEAD, Text = "01", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = statsCard, Position = UDim2.fromOffset(36, 8), Size = UDim2.fromOffset(140, 22), Font = FONT_HEAD, Text = "LIVE STATS", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	makeLabel({ Parent = statsCard, Position = UDim2.fromOffset(160, 14), Size = UDim2.fromOffset(78, 11), Font = FONT_BOLD, Text = "SESSION", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(statsCard, 14, 33, 224)

	local statDefs = {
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
		local rowY = 40 + (index - 1) * 16
		makeLabel({ Parent = statsCard, Position = UDim2.fromOffset(14, rowY + 3), Size = UDim2.fromOffset(112, 11), Font = FONT_BOLD, Text = item.label, TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })
		statLabels[item.key] = makeLabel({ Parent = statsCard, Position = UDim2.fromOffset(112, rowY), Size = UDim2.fromOffset(126, 16), Font = FONT_HEAD, Text = "--", TextColor3 = PAL.Text, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 })
	end

	local plansCard = makePanel(ctx, page, 284, 286, 380, 188, { radius = 8 })
	makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(14, 10), Size = UDim2.fromOffset(22, 16), Font = FONT_HEAD, Text = "02", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(36, 8), Size = UDim2.fromOffset(170, 22), Font = FONT_HEAD, Text = "PLAN SCORES", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	local contextLabel = makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(228, 14), Size = UDim2.fromOffset(138, 11), Font = FONT_BOLD, Text = "CONTEXT 0", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(plansCard, 14, 33, 352)

	makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(16, 38), Size = UDim2.fromOffset(120, 10), Font = FONT_BOLD, Text = "PLAN", TextColor3 = PAL.Dim, TextSize = 7, ZIndex = 5 })
	makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(166, 38), Size = UDim2.fromOffset(36, 10), Font = FONT_BOLD, Text = "PLAYS", TextColor3 = PAL.Dim, TextSize = 7, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(204, 38), Size = UDim2.fromOffset(48, 10), Font = FONT_BOLD, Text = "MEAN", TextColor3 = PAL.Dim, TextSize = 7, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(254, 38), Size = UDim2.fromOffset(48, 10), Font = FONT_BOLD, Text = "UCB", TextColor3 = PAL.Dim, TextSize = 7, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })

	local ROW_COUNT = 18
	local ROW_H = 17
	local planScroll = new("ScrollingFrame", {
		Name = "PlanScores",
		Active = true,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 50),
		Size = UDim2.fromOffset(356, 130),
		CanvasSize = UDim2.new(0, 0, 0, ROW_COUNT * ROW_H + 4),
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = PAL.Accent,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ZIndex = 5,
	}, plansCard)

	local planRows = {}
	for index = 1, ROW_COUNT do
		local row = new("Frame", {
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
		local nameLabel = makeLabel({ Parent = row, Position = UDim2.fromOffset(5, 2), Size = UDim2.fromOffset(146, 13), Font = FONT_BOLD, Text = "", TextColor3 = PAL.Text, TextSize = 8, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 6 })
		local playsLabel = makeLabel({ Parent = row, Position = UDim2.fromOffset(154, 2), Size = UDim2.fromOffset(36, 13), Font = FONT_HEAD, Text = "0", TextColor3 = PAL.Muted, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 })
		local meanLabel = makeLabel({ Parent = row, Position = UDim2.fromOffset(192, 2), Size = UDim2.fromOffset(48, 13), Font = FONT_HEAD, Text = "+0.00", TextColor3 = PAL.Text, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 })
		local ucbLabel = makeLabel({ Parent = row, Position = UDim2.fromOffset(242, 2), Size = UDim2.fromOffset(48, 13), Font = FONT_HEAD, Text = "+0.00", TextColor3 = PAL.AccentSoft, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 })
		local dot = new("Frame", { Name = "Eligible", Active = false, BackgroundColor3 = PAL.Dim, BorderSizePixel = 0, Position = UDim2.fromOffset(300, 5), Size = UDim2.fromOffset(5, 5), ZIndex = 6 }, row)
		rounded(dot, 3)
		planRows[index] = { root = row, name = nameLabel, plays = playsLabel, mean = meanLabel, ucb = ucbLabel, dot = dot }
	end
	local planEmpty = makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(18, 66), Size = UDim2.fromOffset(330, 28), Font = FONT_BODY, Text = "No plan scores yet. Enable the fight brain to start learning.", TextColor3 = PAL.Dim, TextSize = 9, TextWrapped = true, Visible = false, ZIndex = 7 })

	makeActionButton(ctx, page, 24, 482, 132, 40, "SAVE BRAIN", "accent", function()
		saveBrainFromGui(ctx)
	end, { fontSize = 10 })
	local resetButton = makeActionButton(ctx, page, 164, 482, 148, 40, "RESET LEARNING", "danger", function()
		local now = os.clock()
		if now < (ctx.resetArmedUntil or 0) then
			ctx.resetArmedUntil = 0
			if type(ctx.api.resetBrain) == "function" then
				pcall(ctx.api.resetBrain)
			end
			notify(ctx, "Learning data reset.", PAL.Ember)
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
	local clearButton = makeActionButton(ctx, page, 320, 482, 148, 40, "CLEAR MY INPUTS", "danger", function()
		local now = os.clock()
		if now < (ctx.recorderClearArmedUntil or 0) then
			ctx.recorderClearArmedUntil = 0
			local cleared = true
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
	local actionHint = makeLabel({ Parent = page, Position = UDim2.fromOffset(476, 484), Size = UDim2.fromOffset(188, 36), Font = FONT_BODY, Text = "", TextColor3 = PAL.Dim, TextSize = 8, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Right, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 5 })

	addRefresher(ctx, function()
		local fightOn = config.Fights.Enabled == true
		local trainingOn = config.Brain.Training == true
		trainingSwitch.set(trainingOn, false)
		trainingState.Text = trainingOn and "ON" or "OFF"
		trainingState.TextColor3 = trainingOn and PAL.Success or PAL.Muted

		local recStats: any = {}
		if ctx.api.recorder and type(ctx.api.recorder.getStats) == "function" then
			local okRec, resultRec = pcall(ctx.api.recorder.getStats)
			if okRec and type(resultRec) == "table" then
				recStats = resultRec
			end
		end
		local recorderOn = config.Recorder ~= nil and config.Recorder.Enabled == true
		local recordingNow = recStats.recording == true
		recSwitch.set(recorderOn, false)
		if not recorderOn then
			recState.Text = "OFF"
			recState.TextColor3 = PAL.Muted
		elseif recordingNow then
			recState.Text = "REC"
			recState.TextColor3 = PAL.Success
		else
			recState.Text = "PAUSED"
			recState.TextColor3 = PAL.AccentSoft
		end

		headerState.Text = fightOn and (trainingOn and "TRAINING" or "FIGHTING") or "IDLE"
		headerState.TextColor3 = fightOn and (trainingOn and PAL.Success or PAL.AccentSoft) or PAL.Dim

		if os.clock() < (ctx.resetArmedUntil or 0) then
			resetButton.setText("CONFIRM RESET")
		else
			resetButton.setText("RESET LEARNING")
		end
		if os.clock() < (ctx.recorderClearArmedUntil or 0) then
			clearButton.setText("CONFIRM CLEAR")
		else
			clearButton.setText("CLEAR MY INPUTS")
		end
		local recLine = recorderOn and (recordingNow and "recording" or "paused in fight") or "recorder off"
		actionHint.Text = string.format(
			"%s | %d inputs, %d patterns | %s",
			trainingOn and "Learning ON" or "Learning PAUSED",
			math.floor(tonumber(recStats.events) or 0),
			math.floor(tonumber(recStats.patterns) or 0),
			recLine
		)
		actionHint.TextColor3 = trainingOn and PAL.Success or PAL.Dim

		local stats = readBrainStats(ctx)
		statLabels.fights.Text = tostring(roundValue(stats.fights or 0))
		statLabels.wins.Text = tostring(roundValue(stats.wins or 0))
		statLabels.losses.Text = tostring(roundValue(stats.losses or 0))
		statLabels.kills.Text = tostring(roundValue(stats.kills or 0))
		statLabels.deaths.Text = tostring(roundValue(stats.deaths or 0))
		statLabels.damageDealt.Text = formatCount(stats.damageDealt or 0)
		local avg = tonumber(stats.avgReward) or 0
		statLabels.avgReward.Text = formatReward(avg)
		statLabels.avgReward.TextColor3 = avg > 0 and PAL.Success or (avg < 0 and PAL.AccentSoft or PAL.Text)
		statLabels.contextCount.Text = tostring(roundValue(stats.contextCount or 0))
		local lastPlan = stats.lastPlan
		if type(lastPlan) == "string" and lastPlan ~= "" and lastPlan ~= "none" then
			statLabels.lastPlan.Text = truncate(lastPlan, 16)
			statLabels.lastPlan.TextColor3 = PAL.AccentSoft
		else
			statLabels.lastPlan.Text = "--"
			statLabels.lastPlan.TextColor3 = PAL.Dim
		end
		contextLabel.Text = "CONTEXT " .. tostring(roundValue(stats.contextCount or 0))

		local scores = {}
		if ctx.api.brain and type(ctx.api.brain.getPlanScores) == "function" then
			local okScores, result = pcall(ctx.api.brain.getPlanScores)
			if okScores and type(result) == "table" then
				scores = result
			end
		end
		table.sort(scores, function(a: any, b: any): boolean
			return (tonumber(a.ucb) or 0) > (tonumber(b.ucb) or 0)
		end)
		planEmpty.Visible = #scores == 0
		for index = 1, ROW_COUNT do
			local row = planRows[index]
			local entry = scores[index]
			if entry then
				row.root.Visible = true
				row.root.BackgroundTransparency = index == 1 and 0.78 or 1
				local eligible = entry.eligible == true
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
	end)
end

local function buildSettings(ctx: any, page: any)
	local config = ctx.config
	pageHeader(ctx, page, "05", "SETTINGS", "INPUTS AND INTERFACE")

	makeLabel({ Parent = page, Position = UDim2.fromOffset(470, 11), Size = UDim2.fromOffset(170, 12), Font = FONT_BOLD, Text = "BUILD VERSION", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	makeLabel({ Parent = page, Position = UDim2.fromOffset(470, 25), Size = UDim2.fromOffset(170, 24), Font = FONT_HEAD, Text = "v" .. SSF.Version, TextColor3 = PAL.AccentSoft, TextSize = 19, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })

	local keysCard = makePanel(ctx, page, 24, 82, 640, 164, { radius = 8 })
	makeLabel({ Parent = keysCard, Position = UDim2.fromOffset(16, 10), Size = UDim2.fromOffset(22, 16), Font = FONT_HEAD, Text = "01", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = keysCard, Position = UDim2.fromOffset(40, 8), Size = UDim2.fromOffset(200, 22), Font = FONT_HEAD, Text = "KEYBINDS", TextColor3 = PAL.Text, TextSize = 17, ZIndex = 5 })
	makeLabel({ Parent = keysCard, Position = UDim2.fromOffset(350, 14), Size = UDim2.fromOffset(274, 11), Font = FONT_BOLD, Text = "CLICK A KEYCAP, THEN PRESS A KEY", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(keysCard, 16, 36, 608)

	local keybindDefs = {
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
		local rowY = 46 + (index - 1) * 36
		makeLabel({ Parent = keysCard, Position = UDim2.fromOffset(16, rowY + 2), Size = UDim2.fromOffset(330, 14), Font = FONT_BOLD, Text = item.title, TextColor3 = PAL.Text, TextSize = 10, ZIndex = 5 })
		makeLabel({ Parent = keysCard, Position = UDim2.fromOffset(16, rowY + 17), Size = UDim2.fromOffset(360, 12), Font = FONT_BODY, Text = item.desc, TextColor3 = PAL.Dim, TextSize = 9, ZIndex = 5 })
		local captureHint = makeLabel({ Parent = keysCard, Position = UDim2.fromOffset(380, rowY + 11), Size = UDim2.fromOffset(104, 10), Font = FONT_BOLD, Text = "PRESS A KEY", TextColor3 = PAL.AccentSoft, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, Visible = false, ZIndex = 5 })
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

	local interfaceCard = makePanel(ctx, page, 24, 254, 312, 118, { radius = 8 })
	makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(14, 10), Size = UDim2.fromOffset(22, 16), Font = FONT_HEAD, Text = "02", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(36, 8), Size = UDim2.fromOffset(140, 22), Font = FONT_HEAD, Text = "INTERFACE", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	addDivider(interfaceCard, 14, 34, 284)
	makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(14, 44), Size = UDim2.fromOffset(180, 14), Font = FONT_BOLD, Text = "STATUS HUD OVERLAY", TextColor3 = PAL.Text, TextSize = 10, ZIndex = 5 })
	makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(14, 59), Size = UDim2.fromOffset(190, 12), Font = FONT_BODY, Text = "Live status and ping while playing.", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 6 })
	local hudStateLabel = makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(206, 51), Size = UDim2.fromOffset(38, 12), Font = FONT_BOLD, Text = "OFF", TextColor3 = PAL.Muted, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local hudSwitch = makeSwitch(ctx, interfaceCard, 252, 46, {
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
	local interfaceHint = makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(14, 82), Size = UDim2.fromOffset(284, 26), Font = FONT_BODY, Text = "", TextColor3 = PAL.Dim, TextSize = 8, TextWrapped = true, ZIndex = 5 })
	addRefresher(ctx, function()
		local hudOn = ctx.options.hud == true
		hudSwitch.set(hudOn, false)
		hudStateLabel.Text = hudOn and "ON" or "OFF"
		hudStateLabel.TextColor3 = hudOn and PAL.Success or PAL.Muted
		interfaceHint.Text = "GUI key: " .. keyLabel(config.Keys.Gui) .. ". Hidden panel leaves the S&S chip on screen."
	end)

	local licenseCard = makePanel(ctx, page, 344, 254, 320, 118, { radius = 8 })
	makeLabel({ Parent = licenseCard, Position = UDim2.fromOffset(14, 10), Size = UDim2.fromOffset(22, 16), Font = FONT_HEAD, Text = "03", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = licenseCard, Position = UDim2.fromOffset(36, 8), Size = UDim2.fromOffset(240, 22), Font = FONT_HEAD, Text = "LICENSE AND CREDITS", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	addDivider(licenseCard, 14, 34, 292)
	makeLabel({ Parent = licenseCard, Position = UDim2.fromOffset(14, 43), Size = UDim2.fromOffset(292, 14), Font = FONT_BOLD, Text = "Auto Block: Original work by Ayer (@aristooey)", TextColor3 = PAL.AccentSoft, TextSize = 9, ZIndex = 5 })
	makeLabel({ Parent = licenseCard, Position = UDim2.fromOffset(14, 60), Size = UDim2.fromOffset(292, 34), Font = FONT_BODY, Text = "M1AutoBlock is used under the MIT License with Attribution Requirement. Source: gitlab.com/aristooey/open-source", TextColor3 = PAL.Muted, TextSize = 8, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 5 })
	makeLabel({ Parent = licenseCard, Position = UDim2.fromOffset(14, 96), Size = UDim2.fromOffset(292, 12), Font = FONT_BODY, Text = "SigmaAndSkibidi Fights - new build v" .. SSF.Version, TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })

	local sessionCard = makePanel(ctx, page, 24, 380, 640, 130, { radius = 8 })
	makeLabel({ Parent = sessionCard, Position = UDim2.fromOffset(16, 12), Size = UDim2.fromOffset(22, 16), Font = FONT_HEAD, Text = "04", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = sessionCard, Position = UDim2.fromOffset(40, 8), Size = UDim2.fromOffset(260, 22), Font = FONT_HEAD, Text = "SESSION AND DATA", TextColor3 = PAL.Text, TextSize = 17, ZIndex = 5 })
	makeLabel({ Parent = sessionCard, Position = UDim2.fromOffset(400, 15), Size = UDim2.fromOffset(224, 11), Font = FONT_BOLD, Text = "SAVED BRAIN DATA STAYS ON DISK", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(sessionCard, 16, 36, 608)
	makeLabel({ Parent = sessionCard, Position = UDim2.fromOffset(16, 45), Size = UDim2.fromOffset(430, 36), Font = FONT_BODY, Text = "Save writes the learning state to SigmaAndSkibidiFights/brain_v2.json when file access is available. Unload stops every module, releases inputs and removes the GUI.", TextColor3 = PAL.Muted, TextSize = 9, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 5 })
	makeActionButton(ctx, sessionCard, 16, 88, 132, 34, "SAVE BRAIN", "accent", function()
		saveBrainFromGui(ctx)
	end, { fontSize = 9 })
	local unloadButton = makeActionButton(ctx, sessionCard, 160, 88, 152, 34, "UNLOAD SCRIPT", "danger", function()
		local now = os.clock()
		if now < (ctx.unloadArmedUntil or 0) then
			ctx.unloadArmedUntil = 0
			if type(ctx.api.unload) == "function" then
				local okCall = pcall(ctx.api.unload)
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
local function makeNav(ctx: any, sidebar: Instance, def: any, y: number): any
	local active = false
	local hover = false
	local button = makeButton({
		Parent = sidebar,
		Position = UDim2.fromOffset(14, y),
		Size = UDim2.fromOffset(204, 46),
		BackgroundColor3 = PAL.SurfaceHi,
		BackgroundTransparency = 1,
		ZIndex = 5,
	})
	rounded(button, 8)
	local buttonStroke = stroke(button, PAL.Stroke, 1, 1)
	local icon = new("Frame", {
		Name = "Icon",
		Active = false,
		BackgroundColor3 = PAL.SurfaceHi,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 10),
		Size = UDim2.fromOffset(26, 26),
		ZIndex = 6,
	}, button)
	rounded(icon, 6)
	local iconStroke = stroke(icon, PAL.StrokeSoft, 1)
	local iconLabel = makeLabel({
		Parent = icon,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		Font = FONT_HEAD,
		Text = def.icon,
		TextColor3 = PAL.Muted,
		TextSize = 9,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 7,
	})
	local label = makeLabel({
		Parent = button,
		Position = UDim2.fromOffset(48, 5),
		Size = UDim2.fromOffset(122, 20),
		Font = FONT_HEAD,
		Text = def.label,
		TextColor3 = PAL.Muted,
		TextSize = 16,
		ZIndex = 6,
	})
	local subLabel = makeLabel({
		Parent = button,
		Position = UDim2.fromOffset(49, 24),
		Size = UDim2.fromOffset(122, 10),
		Font = FONT_BOLD,
		Text = def.sub,
		TextColor3 = PAL.Dim,
		TextSize = 8,
		ZIndex = 6,
	})
	local indexLabel = makeLabel({
		Parent = button,
		Position = UDim2.fromOffset(174, 17),
		Size = UDim2.fromOffset(18, 12),
		Font = FONT_HEAD,
		Text = def.index,
		TextColor3 = PAL.Dim,
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 6,
	})
	attachPress(ctx, button)

	local function apply()
		local bg = PAL.SurfaceHi
		local bgT = 1
		local stC = PAL.Stroke
		local stT = 1
		local ibg = PAL.SurfaceHi
		local istC = PAL.StrokeSoft
		local iTxt = PAL.Muted
		local lTxt = PAL.Muted
		local sTxt = PAL.Dim
		local nTxt = PAL.Dim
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
		iconLabel.TextColor3 = iTxt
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
			local nextActive = value == true
			if nextActive == active then
				return
			end
			active = nextActive
			hover = false
			apply()
		end,
	}
end

local function updateHud(ctx: any)
	local hudGui = ctx.hudGui
	if not hudGui then
		return
	end
	local hudOn = ctx.options.hud == true
	hudGui.Enabled = hudOn
	if not hudOn then
		return
	end
	local config = ctx.config
	local fightOn = config.Fights.Enabled == true
	local blockOn = config.AutoBlock.Enabled == true
	local trainingOn = config.Brain.Training == true
	local status = "STANDBY"
	if fightOn then
		status = trainingOn and "TRAINING" or "ARMED"
	elseif blockOn then
		status = "BLOCK ONLY"
	end
	local ms = pingMilliseconds()
	local pingStr = pingText(ms)
	if ctx.hudLabel then
		ctx.hudLabel.Text = string.format("<font color=\"#ff3b4b\">*</font>  %s  <font color=\"#ff8288\">|  %s</font>", status, pingStr)
	end
	if ctx.hudShadow then
		ctx.hudShadow.Text = "*  " .. status .. "  |  " .. pingStr
	end
end

local function buildHud(ctx: any)
	local hudGui = new("ScreenGui", {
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
	local pill = new("Frame", {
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
	local pillStroke = stroke(pill, Color3.fromRGB(78, 20, 30), 1)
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
	local label = new("TextLabel", {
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

local function computeFitScale(ctx: any)
	local size = ctx.screenGui.AbsoluteSize
	local vx = size.X > 0 and size.X or 1280
	local vy = size.Y > 0 and size.Y or 720
	ctx.fitScale = math.clamp(math.min((vx - 16) / 920, (vy - 16) / 600), 0.4, 1)
	return ctx.fitScale
end

local function viewportSize(ctx: any): (number, number)
	local size = ctx.screenGui.AbsoluteSize
	local vx = size.X > 0 and size.X or 1280
	local vy = size.Y > 0 and size.Y or 720
	return vx, vy
end

local function clampChipPosition(ctx: any, x: number, y: number): (number, number)
	local vx, vy = viewportSize(ctx)
	local chipW = 70
	local chipH = 36
	local maxX = math.max(8, vx - chipW - 8)
	local maxY = math.max(8, vy - chipH - 8)
	return math.clamp(x, 8, maxX), math.clamp(y, 8, maxY)
end

local function savedChipPosition(ctx: any): (number, number)
	local saved = getgenv().sigmaandskibidifights_restore_pos
	if type(saved) == "table" then
		local sx = tonumber(saved.X)
		local sy = tonumber(saved.Y)
		if sx and sy then
			return clampChipPosition(ctx, sx, sy)
		end
	end
	return clampChipPosition(ctx, 18, 148)
end

local function placeRestoreChip(ctx: any)
	local x, y = savedChipPosition(ctx)
	ctx.restoreChip.Position = UDim2.fromOffset(x, y)
	ctx.restoreChip.BackgroundTransparency = 0
	ctx.restoreLabel.TextTransparency = 0
	ctx.restoreStroke.Transparency = 0
	ctx.chipScale.Scale = 0.78
	ctx.restoreChip.Visible = true
end

local function openWindow(ctx: any)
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
	local token = ctx.transitionToken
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

local function closeWindow(ctx: any)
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
	local token = ctx.transitionToken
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

local function showNavPage(ctx: any, id: string)
	if ctx.destroyed or ctx.currentPage == id or not ctx.pages[id] then
		return
	end
	local previous = ctx.currentPage
	local first = previous == nil
	local fromRight = true
	if previous ~= nil then
		fromRight = (PAGE_ORDER[id] or 1) > (PAGE_ORDER[previous] or 0)
	end
	ctx.currentPage = id
	for pageId, page in pairs(ctx.pages) do
		local activeTween = ctx.pageTweens[pageId]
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
				local tw = TweenService:Create(page, TWEEN_PAGE, { Position = UDim2.fromOffset(0, 0) })
				ctx.pageTweens[pageId] = tw
				tw:Play()
			end
		else
			page.Visible = false
			page.Position = UDim2.fromOffset(0, 0)
		end
	end
	local indicatorY = (PAGE_Y[id] or 42) + 10
	if first then
		ctx.navIndicator.Position = UDim2.fromOffset(8, indicatorY)
	else
		TweenService:Create(ctx.navIndicator, TWEEN_NAV, { Position = UDim2.fromOffset(8, indicatorY) }):Play()
	end
	for navId, nav in pairs(ctx.navs) do
		nav.setActive(navId == id)
	end
	if ctx.refreshAll then
		ctx.refreshAll()
	end
end

local function refreshAll(ctx: any)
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

local function destroyGui(ctx: any)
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
		local connection = ctx.connections[index]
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
end
function Gui.build(api: any): any
	if not PlayerGui then
		error("SigmaAndSkibidi Fights GUI requires PlayerGui")
	end
	local oldGui = PlayerGui:FindFirstChild("SigmaAndSkibidiFightsGui")
	if oldGui then
		oldGui:Destroy()
	end
	local oldHud = PlayerGui:FindFirstChild("SigmaAndSkibidiFightsHud")
	if oldHud then
		oldHud:Destroy()
	end

	local ctx: any = {
		api = api,
		config = (api and api.config) or CONFIG,
		defaults = SSF.Defaults,
		options = { hud = false },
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
		refreshErrorCount = 0,
	}

	local gui: any = {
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

	local screenGui = new("ScreenGui", {
		Name = "SigmaAndSkibidiFightsGui",
		DisplayOrder = 50,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, PlayerGui)
	ctx.screenGui = screenGui

	local shade = new("Frame", {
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

	local window = new("Frame", {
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
	local windowScale = new("UIScale", { Scale = 1 }, window)
	ctx.windowScale = windowScale

	local titleBar = new("Frame", {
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
	local accentUnderline = new("Frame", {
		Name = "AccentUnderline",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 51),
		Size = UDim2.fromOffset(340, 1),
		ZIndex = 6,
	}, titleBar)
	paintGradient(accentUnderline, PAL.AccentHover, PAL.AccentDeep, 0)
	local titleSweep = new("Frame", {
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

	local emblem = new("Frame", {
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
	local dragBar = makeButton({
		Parent = titleBar,
		Name = "DragBar",
		Position = UDim2.fromOffset(252, 0),
		Size = UDim2.fromOffset(300, 52),
		Text = "",
		ZIndex = 8,
	})
	ctx.dragBar = dragBar

	local pingChip = new("Frame", {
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
	local pingDot = new("Frame", {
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
	local pingChipLabel = makeLabel({ Parent = pingChip, Position = UDim2.fromOffset(48, 3), Size = UDim2.fromOffset(38, 20), Font = FONT_HEAD, Text = "-- ms", TextColor3 = PAL.Dim, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 11 })
	ctx.pingDot = pingDot
	ctx.pingChipLabel = pingChipLabel

	local keyChip = new("Frame", {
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
	local keyBadge = new("Frame", {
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
	local topKeyLabel = makeLabel({ Parent = keyBadge, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromScale(1, 1), Font = FONT_HEAD, Text = "E", TextColor3 = PAL.AccentSoft, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 12 })
	ctx.topKeyLabel = topKeyLabel

	local hideButton = makeButton({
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
	local hideStroke = stroke(hideButton, PAL.Stroke, 1)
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

	local sidebar = new("Frame", {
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
	local navIndicator = new("Frame", {
		Name = "NavIndicator",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(8, 52),
		Size = UDim2.fromOffset(3, 26),
		ZIndex = 6,
	}, sidebar)
	rounded(navIndicator, 2)
	paintGradient(navIndicator, PAL.AccentHover, PAL.AccentDeep, 90)
	ctx.navIndicator = navIndicator

	local navDefs = {
		{ id = "home", index = "01", label = "HOME", sub = "OVERVIEW", icon = "HM" },
		{ id = "main", index = "02", label = "MAIN", sub = "AUTO FIGHT", icon = "MN" },
		{ id = "block", index = "03", label = "BLOCK", sub = "DEFENSE", icon = "BL" },
		{ id = "brain", index = "04", label = "BRAIN", sub = "LEARNING", icon = "BR" },
		{ id = "settings", index = "05", label = "SETTINGS", sub = "INPUTS", icon = "ST" },
	}
	for index, def in ipairs(navDefs) do
		local navY = 42 + (index - 1) * 50
		ctx.navs[def.id] = makeNav(ctx, sidebar, def, navY)
	end

	local statusCard = makePanel(ctx, sidebar, 14, 304, 204, 128, { radius = 8 })
	local sideRing = new("Frame", {
		Name = "StatusRing",
		Active = false,
		BackgroundColor3 = PAL.Dim,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 12),
		Size = UDim2.fromOffset(12, 12),
		ZIndex = 6,
	}, statusCard)
	rounded(sideRing, 6)
	local sideDot = new("Frame", {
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

	makeLabel({
		Parent = sidebar,
		Position = UDim2.fromOffset(14, 448),
		Size = UDim2.fromOffset(204, 26),
		Font = FONT_BOLD,
		Text = "AUTO BLOCK: AYER (@ARISTOOEY)",
		TextColor3 = PAL.Dim,
		TextSize = 8,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 6,
	})
	makeLabel({ Parent = sidebar, Position = UDim2.fromOffset(14, 512), Size = UDim2.fromOffset(204, 14), Font = FONT_BOLD, Text = "v" .. SSF.Version .. " - TSB AUTO FIGHT", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 })

	local content = new("Frame", {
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
	local ambient = new("Frame", {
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

	local restoreChip = makeButton({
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
	local restoreStroke = stroke(restoreChip, PAL.AccentDeep, 1)
	local restoreLabel = makeLabel({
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
	local chipScale = new("UIScale", { Scale = 1 }, restoreChip)
	ctx.restoreChip = restoreChip
	ctx.restoreStroke = restoreStroke
	ctx.restoreLabel = restoreLabel
	ctx.chipScale = chipScale

	local toast = makeLabel({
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
	buildSettings(ctx, makePage(ctx, "settings"))

	addRefresher(ctx, function()
		local config = ctx.config
		local ms = pingMilliseconds()
		local pText = pingText(ms)
		local pColor = pingColor(ms)
		ctx.pingChipLabel.Text = pText
		ctx.pingChipLabel.TextColor3 = pColor
		ctx.pingDot.BackgroundColor3 = pColor
		ctx.sidePingLabel.Text = pText
		ctx.sidePingLabel.TextColor3 = pColor
		ctx.topKeyLabel.Text = keyLabel(config.Keys.Toggle)
		ctx.sideKeyLabel.Text = keyLabel(config.Keys.Toggle)

		local fightOn = config.Fights.Enabled == true
		local blockOn = config.AutoBlock.Enabled == true
		local trainingOn = config.Brain.Training == true
		local status = "STANDBY"
		local color = PAL.Dim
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

	local windowDragging = false
	local dragStartMouse = Vector2.zero
	local dragStartCenter = Vector2.zero
	local chipDragging = false
	local chipMoved = false
	local chipStartMouse = Vector2.zero
	local chipStartPos = Vector2.zero

	track(ctx, dragBar.InputBegan, function(inputObject: any)
		if inputObject.UserInputType == Enum.UserInputType.MouseButton1 or inputObject.UserInputType == Enum.UserInputType.Touch then
			windowDragging = true
			dragStartMouse = inputObject.Position
			local absPos = ctx.window.AbsolutePosition
			local absSize = ctx.window.AbsoluteSize
			local basePos = ctx.screenGui.AbsolutePosition
			dragStartCenter = Vector2.new(absPos.X - basePos.X + absSize.X / 2, absPos.Y - basePos.Y + absSize.Y / 2)
		end
	end)

	track(ctx, restoreChip.InputBegan, function(inputObject: any)
		if inputObject.UserInputType == Enum.UserInputType.MouseButton1 or inputObject.UserInputType == Enum.UserInputType.Touch then
			chipDragging = true
			chipMoved = false
			chipStartMouse = inputObject.Position
			local absPos = restoreChip.AbsolutePosition
			local basePos = screenGui.AbsolutePosition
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
		local isMove = inputObject.UserInputType == Enum.UserInputType.MouseMovement or inputObject.UserInputType == Enum.UserInputType.Touch
		if not isMove then
			return
		end
		local delta = inputObject.Position - dragStartMouse
		if windowDragging then
			local vx, vy = viewportSize(ctx)
			local absSize = ctx.window.AbsoluteSize
			local ww = absSize.X > 0 and absSize.X or (920 * ctx.fitScale)
			local wh = absSize.Y > 0 and absSize.Y or (600 * ctx.fitScale)
			local minX = ww / 2 + 8
			local maxX = math.max(minX, vx - ww / 2 - 8)
			local minY = wh / 2 + 8
			local maxY = math.max(minY, vy - wh / 2 - 8)
			local cx = math.clamp(dragStartCenter.X + delta.X, minX, maxX)
			local cy = math.clamp(dragStartCenter.Y + delta.Y, minY, maxY)
			ctx.window.Position = UDim2.fromOffset(cx, cy)
		end
		if chipDragging then
			local chipDelta = inputObject.Position - chipStartMouse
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
				local pos = ctx.restoreChip.Position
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
			local pos = ctx.restoreChip.Position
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
		local now = os.clock()
		if ctx.toastLabel and ctx.toastLabel.Visible and now >= (ctx.toastExpires or 0) then
			ctx.toastLabel.Visible = false
		end
		if ctx.gui and ctx.gui.visible and not ctx.closing then
			for index = 1, #ctx.sheens do
				local sheenGradient = ctx.sheens[index]
				if sheenGradient then
					local phase = (now * 0.115 + index * 0.173) % 1
					sheenGradient.Offset = Vector2.new(-0.9 + phase * 1.8, 0)
				end
			end
			if ctx.titleSweep then
				local cycle = now % 5.2
				local p = math.min(1, cycle / 3.4)
				local eased = p * p * (3 - 2 * p)
				ctx.titleSweep.Position = UDim2.fromOffset(-180 + eased * 1100, 51)
			end
			if ctx.sideRing then
				local pulse = 0.5 + 0.5 * math.sin(now * 2.6)
				ctx.sideRing.BackgroundTransparency = 0.35 + pulse * 0.5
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
