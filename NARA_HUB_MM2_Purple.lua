--[[
	NARA HUB | MURDER MYSTERY 2
	Purple neon premium hub - mobile first
	Tabs: Murder / Character / ESP / Teleport / Settings
	Run twice = old UI is destroyed first (no duplicates).
	Toggle window: floating "N" button (drag it anywhere) or RightShift on PC.
]]

-- previous instance cleanup -------------------------------------------------
local env = (typeof(getgenv) == "function" and getgenv()) or _G
if type(env.NARA_HUB_MM2_DESTROY) == "function" then
	pcall(env.NARA_HUB_MM2_DESTROY)
end

-- services ------------------------------------------------------------------
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then
	return
end

-- constants -----------------------------------------------------------------
local GUI_NAME = "NARA_HUB_MM2"
local WIN_W, WIN_H = 340, 300

local TEXT = Color3.fromRGB(242, 238, 255)
local SUB = Color3.fromRGB(160, 152, 186)
local OFF = Color3.fromRGB(62, 56, 84)
local WHITE = Color3.new(1, 1, 1)
local DANGER_A = Color3.fromRGB(239, 68, 68)
local DANGER_B = Color3.fromRGB(153, 27, 27)
local GHOST_A = Color3.fromRGB(78, 70, 104)
local GHOST_B = Color3.fromRGB(52, 46, 72)

local ROLE_COLORS = {
	Murderer = Color3.fromRGB(255, 70, 70),
	Sheriff = Color3.fromRGB(70, 150, 255),
	Innocent = Color3.fromRGB(120, 240, 175),
}
local KIND_COLORS = {
	success = Color3.fromRGB(74, 222, 128),
	warn = Color3.fromRGB(251, 191, 36),
	error = Color3.fromRGB(248, 113, 113),
}

local Themes = {
	["Purple Neon"] = {
		accent = Color3.fromRGB(176, 96, 255),
		accent2 = Color3.fromRGB(108, 40, 200),
		bgTop = Color3.fromRGB(24, 14, 42),
		bgBottom = Color3.fromRGB(6, 4, 12),
		card = Color3.fromRGB(32, 22, 54),
	},
	["Magenta"] = {
		accent = Color3.fromRGB(244, 86, 170),
		accent2 = Color3.fromRGB(150, 28, 96),
		bgTop = Color3.fromRGB(38, 13, 28),
		bgBottom = Color3.fromRGB(12, 4, 9),
		card = Color3.fromRGB(52, 21, 40),
	},
	["Cyan"] = {
		accent = Color3.fromRGB(40, 214, 240),
		accent2 = Color3.fromRGB(14, 110, 150),
		bgTop = Color3.fromRGB(10, 26, 38),
		bgBottom = Color3.fromRGB(4, 8, 14),
		card = Color3.fromRGB(17, 36, 52),
	},
	["Emerald"] = {
		accent = Color3.fromRGB(52, 230, 140),
		accent2 = Color3.fromRGB(16, 120, 76),
		bgTop = Color3.fromRGB(10, 32, 23),
		bgBottom = Color3.fromRGB(4, 10, 8),
		card = Color3.fromRGB(17, 46, 35),
	},
}
local ThemeOrder = { "Purple Neon", "Magenta", "Cyan", "Emerald" }

local DEFAULT_SETTINGS = { scale = 1, transparency = 0.04, theme = "Purple Neon" }
local settings = {
	scale = DEFAULT_SETTINGS.scale,
	transparency = DEFAULT_SETTINGS.transparency,
	theme = DEFAULT_SETTINGS.theme,
}

-- lifecycle / connections ---------------------------------------------------
local alive = true
local connections = {}
local destroyAll -- assigned near the end

local function keep(conn)
	table.insert(connections, conn)
	return conn
end

local function tween(obj, time, props, style, dir)
	local t = TweenService:Create(
		obj,
		TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
		props
	)
	t:Play()
	return t
end

-- theme system --------------------------------------------------------------
local Theme = Themes[settings.theme]
local themeBinders = {}

local function bindTheme(fn)
	table.insert(themeBinders, fn)
	fn(Theme)
end

local function applyTheme(name)
	local t = Themes[name]
	if not t then
		return
	end
	Theme = t
	settings.theme = name
	for _, fn in ipairs(themeBinders) do
		pcall(fn, Theme)
	end
end

-- instance helpers ----------------------------------------------------------
local function new(class, props, children)
	local inst = Instance.new(class)
	local parent
	if props then
		for k, v in pairs(props) do
			if k == "Parent" then
				parent = v
			else
				inst[k] = v
			end
		end
	end
	if children then
		for _, c in ipairs(children) do
			c.Parent = inst
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function corner(parent, r)
	return new("UICorner", { CornerRadius = UDim.new(0, r), Parent = parent })
end

local function stroke(parent, thickness, color, transparency)
	return new("UIStroke", {
		Thickness = thickness,
		Color = color or WHITE,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

local orderCounter = setmetatable({}, { __mode = "k" })
local function place(page, inst)
	orderCounter[page] = (orderCounter[page] or 0) + 1
	inst.LayoutOrder = orderCounter[page]
	inst.Parent = page
end

local function pressFx(btn, radius)
	local sc = new("UIScale", { Scale = 1, Parent = btn })
	local flash = new("Frame", {
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 5,
		Parent = btn,
	})
	corner(flash, radius or 8)
	keep(btn.MouseButton1Down:Connect(function()
		tween(sc, 0.07, { Scale = 0.96 })
		flash.BackgroundTransparency = 0.82
	end))
	local function release()
		tween(sc, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
		tween(flash, 0.25, { BackgroundTransparency = 1 })
	end
	keep(btn.MouseButton1Up:Connect(release))
	keep(btn.MouseLeave:Connect(release))
end

-- screen gui ----------------------------------------------------------------
local function guiRoots()
	local roots = {}
	if typeof(gethui) == "function" then
		local ok, r = pcall(gethui)
		if ok and r then
			table.insert(roots, r)
		end
	end
	local ok, cg = pcall(function()
		return game:GetService("CoreGui")
	end)
	if ok and cg then
		table.insert(roots, cg)
	end
	local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if pg then
		table.insert(roots, pg)
	end
	return roots
end

for _, r in ipairs(guiRoots()) do
	pcall(function()
		for _, n in ipairs({ GUI_NAME, "NARA_HUB_MM2_Gui" }) do
			local old = r:FindFirstChild(n)
			if old then
				old:Destroy()
			end
		end
	end)
end

local gui = new("ScreenGui", {
	Name = GUI_NAME,
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 999,
})
for _, r in ipairs(guiRoots()) do
	pcall(function()
		gui.Parent = r
	end)
	if gui.Parent then
		break
	end
end
if not gui.Parent then
	gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
end

local function viewport()
	local v = gui.AbsoluteSize
	if v.X <= 0 or v.Y <= 0 then
		local cam = workspace.CurrentCamera
		if cam then
			v = cam.ViewportSize
		end
	end
	return v
end

local function clampToScreen(target)
	local vp = viewport()
	local ap, as = target.AbsolutePosition, target.AbsoluteSize
	local m = 6
	local dx, dy = 0, 0
	if ap.X < m then
		dx = m - ap.X
	elseif ap.X + as.X > vp.X - m then
		dx = (vp.X - m) - (ap.X + as.X)
	end
	if ap.Y < m then
		dy = m - ap.Y
	elseif ap.Y + as.Y > vp.Y - m then
		dy = (vp.Y - m) - (ap.Y + as.Y)
	end
	if dx ~= 0 or dy ~= 0 then
		local p = target.Position
		target.Position = UDim2.new(p.X.Scale, p.X.Offset + dx, p.Y.Scale, p.Y.Offset + dy)
	end
end

local function makeDraggable(target, handle, onTap)
	local dragging, dragInput, startPos, startPt, moved = false, nil, nil, nil, false
	keep(handle.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = true
			moved = false
			dragInput = input
			startPt = Vector2.new(input.Position.X, input.Position.Y)
			startPos = target.Position
		end
	end))
	keep(UserInputService.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		if input == dragInput or input.UserInputType == Enum.UserInputType.MouseMovement then
			local d = Vector2.new(input.Position.X, input.Position.Y) - startPt
			if d.Magnitude > 6 then
				moved = true
			end
			if moved then
				target.Position =
					UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
				clampToScreen(target)
			end
		end
	end))
	keep(UserInputService.InputEnded:Connect(function(input)
		if not dragging then
			return
		end
		local isEnd = input == dragInput
			or (
				dragInput
				and dragInput.UserInputType == Enum.UserInputType.MouseButton1
				and input.UserInputType == Enum.UserInputType.MouseButton1
			)
		if isEnd then
			dragging = false
			if not moved and onTap then
				onTap()
			end
		end
	end))
end

-- window --------------------------------------------------------------------
local root = new("Frame", {
	Name = "Root",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	Size = UDim2.fromOffset(WIN_W, WIN_H),
	BackgroundTransparency = 1,
	Visible = false,
	Parent = gui,
})
local rootScale = new("UIScale", { Scale = 1, Parent = root })

local main = new("CanvasGroup", {
	Name = "Main",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	GroupTransparency = 1,
	Active = true,
	Parent = root,
})
local animScale = new("UIScale", { Scale = 0.86, Parent = main })
corner(main, 14)
local mainStroke = stroke(main, 1.6)
local strokeGrad = new("UIGradient", { Rotation = 45, Parent = mainStroke })

local body = new("Frame", {
	Name = "Body",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = WHITE,
	BackgroundTransparency = settings.transparency,
	BorderSizePixel = 0,
	Active = true,
	Parent = main,
})
local bodyGrad = new("UIGradient", { Rotation = 90, Parent = body })

bindTheme(function(T)
	strokeGrad.Color = ColorSequence.new(T.accent, T.accent2)
	bodyGrad.Color = ColorSequence.new(T.bgTop, T.bgBottom)
end)

local function updateScale()
	local vp = viewport()
	local fit = math.min(1, (vp.X - 24) / WIN_W, (vp.Y - 24) / WIN_H)
	if UserInputService.TouchEnabled and vp.Y < 600 then
		fit = fit * 0.85
	end
	local s = math.max(fit, 0.4) * settings.scale
	local maxS = math.min((vp.X - 12) / WIN_W, (vp.Y - 12) / WIN_H)
	rootScale.Scale = math.max(0.35, math.min(s, maxS))
	clampToScreen(root)
end
keep(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateScale))

-- header
local header = new("Frame", {
	Name = "Header",
	Size = UDim2.new(1, 0, 0, 40),
	BackgroundTransparency = 1,
	Parent = body,
})
local titleLbl = new("TextLabel", {
	Position = UDim2.new(0, 14, 0, 5),
	Size = UDim2.new(1, -100, 0, 20),
	BackgroundTransparency = 1,
	Text = "NARA HUB",
	Font = Enum.Font.GothamBlack,
	TextSize = 16,
	TextColor3 = WHITE,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = header,
})
local titleGrad = new("UIGradient", { Parent = titleLbl })
bindTheme(function(T)
	titleGrad.Color = ColorSequence.new(T.accent, WHITE)
end)
new("TextLabel", {
	Position = UDim2.new(0, 14, 0, 24),
	Size = UDim2.new(1, -100, 0, 12),
	BackgroundTransparency = 1,
	Text = "MURDER MYSTERY 2",
	Font = Enum.Font.GothamMedium,
	TextSize = 9,
	TextColor3 = SUB,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = header,
})

local function headerButton(text, xOff)
	local b = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, xOff, 0, 20),
		Size = UDim2.fromOffset(26, 26),
		Text = text,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextColor3 = TEXT,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Parent = header,
	})
	corner(b, 8)
	bindTheme(function(T)
		b.BackgroundColor3 = T.card
	end)
	pressFx(b, 8)
	return b
end
local minBtn = headerButton("-", -44)
local closeBtn = headerButton("x", -10)

-- tab bar + page container
local tabBar = new("ScrollingFrame", {
	Name = "TabBar",
	Position = UDim2.new(0, 10, 0, 44),
	Size = UDim2.new(1, -20, 0, 30),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 0,
	ScrollingDirection = Enum.ScrollingDirection.X,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.X,
	Parent = body,
})
new("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	Padding = UDim.new(0, 6),
	SortOrder = Enum.SortOrder.LayoutOrder,
	VerticalAlignment = Enum.VerticalAlignment.Center,
	Parent = tabBar,
})

local pageHolder = new("Frame", {
	Name = "Pages",
	Position = UDim2.new(0, 10, 0, 80),
	Size = UDim2.new(1, -20, 1, -90),
	BackgroundTransparency = 1,
	ClipsDescendants = true,
	Parent = body,
})

-- notifications ---------------------------------------------------------------
local notifHolder = new("Frame", {
	Name = "Notifications",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 12),
	Size = UDim2.fromOffset(250, 320),
	BackgroundTransparency = 1,
	Parent = gui,
})
new("UIListLayout", {
	Padding = UDim.new(0, 6),
	SortOrder = Enum.SortOrder.LayoutOrder,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	Parent = notifHolder,
})
local notifScale = new("UIScale", { Scale = 1, Parent = notifHolder })
local toastCount = 0

local function notify(title, text, kind, duration)
	if not alive then
		return
	end
	toastCount += 1
	local accent = KIND_COLORS[kind or ""] or Theme.accent

	-- keep at most 4 toasts
	local holders = {}
	for _, c in ipairs(notifHolder:GetChildren()) do
		if c:IsA("Frame") then
			table.insert(holders, c)
		end
	end
	table.sort(holders, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	while #holders >= 4 do
		holders[1]:Destroy()
		table.remove(holders, 1)
	end

	local holder = new("Frame", {
		LayoutOrder = toastCount,
		Size = UDim2.new(1, 0, 0, 46),
		BackgroundTransparency = 1,
		Parent = notifHolder,
	})
	local toast = new("CanvasGroup", {
		Position = UDim2.new(0, 0, 0, -12),
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = Theme.card,
		BorderSizePixel = 0,
		GroupTransparency = 1,
		Parent = holder,
	})
	corner(toast, 10)
	stroke(toast, 1, accent, 0.35)
	local bar = new("Frame", {
		Position = UDim2.new(0, 8, 0, 8),
		Size = UDim2.new(0, 3, 1, -16),
		BackgroundColor3 = accent,
		BorderSizePixel = 0,
		Parent = toast,
	})
	corner(bar, 2)
	new("TextLabel", {
		Position = UDim2.new(0, 20, 0, 6),
		Size = UDim2.new(1, -28, 0, 16),
		BackgroundTransparency = 1,
		Text = title,
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextColor3 = TEXT,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = toast,
	})
	new("TextLabel", {
		Position = UDim2.new(0, 20, 0, 23),
		Size = UDim2.new(1, -28, 0, 16),
		BackgroundTransparency = 1,
		Text = text or "",
		Font = Enum.Font.Gotham,
		TextSize = 11,
		TextColor3 = SUB,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = toast,
	})
	tween(toast, 0.25, { GroupTransparency = 0, Position = UDim2.new(0, 0, 0, 0) }, Enum.EasingStyle.Quint)

	task.delay(duration or 2.6, function()
		if not alive or not holder.Parent then
			return
		end
		tween(toast, 0.22, { GroupTransparency = 1, Position = UDim2.new(0, 0, 0, -10) })
		task.delay(0.25, function()
			if holder.Parent then
				holder:Destroy()
			end
		end)
	end)
end

-- components ------------------------------------------------------------------
local function card(h)
	local f = new("Frame", { Size = UDim2.new(1, 0, 0, h), BorderSizePixel = 0 })
	corner(f, 10)
	bindTheme(function(T)
		f.BackgroundColor3 = T.card
	end)
	return f
end

local function section(page, text)
	local l = new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 18),
		BackgroundTransparency = 1,
		Text = string.upper(text),
		Font = Enum.Font.GothamBold,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	bindTheme(function(T)
		l.TextColor3 = T.accent
	end)
	place(page, l)
end

local function row(page, title)
	local f = card(32)
	new("TextLabel", {
		Position = UDim2.new(0, 12, 0, 0),
		Size = UDim2.new(0.45, -12, 1, 0),
		BackgroundTransparency = 1,
		Text = title,
		Font = Enum.Font.GothamMedium,
		TextSize = 12,
		TextColor3 = SUB,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = f,
	})
	local val = new("TextLabel", {
		Position = UDim2.new(0.45, 0, 0, 0),
		Size = UDim2.new(0.55, -12, 1, 0),
		BackgroundTransparency = 1,
		Text = "-",
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextColor3 = TEXT,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = f,
	})
	place(page, f)
	local last
	return function(txt, color)
		if txt ~= last then
			last = txt
			val.Text = txt
		end
		val.TextColor3 = color or TEXT
	end
end

local function toggle(page, text, default, callback)
	local f = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 40),
		Text = "",
		AutoButtonColor = false,
		BorderSizePixel = 0,
	})
	corner(f, 10)
	bindTheme(function(T)
		f.BackgroundColor3 = T.card
	end)
	new("TextLabel", {
		Position = UDim2.new(0, 12, 0, 0),
		Size = UDim2.new(1, -70, 1, 0),
		BackgroundTransparency = 1,
		Text = text,
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextColor3 = TEXT,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = f,
	})
	local pill = new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(40, 22),
		BorderSizePixel = 0,
		Parent = f,
	})
	corner(pill, 11)
	local knob = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
		Parent = pill,
	})
	corner(knob, 8)

	local state = default and true or false
	local function render(animate)
		local c = state and Theme.accent or OFF
		local p = state and UDim2.new(0, 21, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
		if animate then
			tween(pill, 0.18, { BackgroundColor3 = c })
			tween(knob, 0.18, { Position = p }, Enum.EasingStyle.Back)
		else
			pill.BackgroundColor3 = c
			knob.Position = p
		end
	end
	bindTheme(function()
		render(false)
	end)
	pressFx(f, 10)
	keep(f.MouseButton1Click:Connect(function()
		state = not state
		render(true)
		callback(state)
	end))
	place(page, f)

	local obj = {}
	function obj.Set(v, silent)
		state = v and true or false
		render(true)
		if not silent then
			callback(state)
		end
	end
	function obj.Get()
		return state
	end
	return obj
end

local function slider(page, text, min, max, default, step, suffix, callback)
	local f = card(56)
	new("TextLabel", {
		Position = UDim2.new(0, 12, 0, 6),
		Size = UDim2.new(1, -90, 0, 20),
		BackgroundTransparency = 1,
		Text = text,
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextColor3 = TEXT,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = f,
	})
	local valueLbl = new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 6),
		Size = UDim2.fromOffset(70, 20),
		BackgroundTransparency = 1,
		Text = "",
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = f,
	})
	local bar = new("Frame", {
		Position = UDim2.new(0, 14, 0, 38),
		Size = UDim2.new(1, -28, 0, 6),
		BackgroundColor3 = OFF,
		BorderSizePixel = 0,
		Parent = f,
	})
	corner(bar, 3)
	local fill = new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BorderSizePixel = 0,
		Parent = bar,
	})
	corner(fill, 3)
	local knob = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(18, 18),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = bar,
	})
	corner(knob, 9)
	local knobStroke = stroke(knob, 2)
	bindTheme(function(T)
		fill.BackgroundColor3 = T.accent
		knobStroke.Color = T.accent
		valueLbl.TextColor3 = T.accent
	end)
	local hit = new("TextButton", {
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Position = UDim2.new(0, 0, 0, 24),
		Size = UDim2.new(1, 0, 0, 32),
		Parent = f,
	})

	local value = default
	local function fmt(v)
		if step < 1 then
			return string.format("%.2f", v)
		end
		return tostring(math.floor(v + 0.5))
	end
	local function setValue(v, silent)
		v = math.clamp(math.floor((v - min) / step + 0.5) * step + min, min, max)
		value = v
		local a = (v - min) / (max - min)
		fill.Size = UDim2.fromScale(a, 1)
		knob.Position = UDim2.fromScale(a, 0.5)
		valueLbl.Text = fmt(v) .. (suffix or "")
		if not silent then
			callback(v)
		end
	end
	setValue(default, true)

	local dragging, dragInput = false, nil
	local function fromX(x)
		local w = bar.AbsoluteSize.X
		if w <= 0 then
			return
		end
		setValue(min + (max - min) * math.clamp((x - bar.AbsolutePosition.X) / w, 0, 1))
	end
	keep(hit.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = true
			dragInput = input
			page.ScrollingEnabled = false
			tween(knob, 0.1, { Size = UDim2.fromOffset(22, 22) })
			fromX(input.Position.X)
		end
	end))
	keep(UserInputService.InputChanged:Connect(function(input)
		if dragging and (input == dragInput or input.UserInputType == Enum.UserInputType.MouseMovement) then
			fromX(input.Position.X)
		end
	end))
	keep(UserInputService.InputEnded:Connect(function(input)
		if not dragging then
			return
		end
		if
			input == dragInput
			or (
				dragInput.UserInputType == Enum.UserInputType.MouseButton1
				and input.UserInputType == Enum.UserInputType.MouseButton1
			)
		then
			dragging = false
			page.ScrollingEnabled = true
			tween(knob, 0.15, { Size = UDim2.fromOffset(18, 18) })
		end
	end))
	place(page, f)

	local obj = {}
	function obj.Set(v, silent)
		setValue(v, silent)
	end
	function obj.Get()
		return value
	end
	return obj
end

local function button(parent, text, style, callback)
	local b = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 38),
		Text = text,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = WHITE,
		AutoButtonColor = false,
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
	})
	corner(b, 10)
	local grad = new("UIGradient", { Rotation = 0, Parent = b })
	bindTheme(function(T)
		if style == "danger" then
			grad.Color = ColorSequence.new(DANGER_A, DANGER_B)
		elseif style == "ghost" then
			grad.Color = ColorSequence.new(GHOST_A, GHOST_B)
		else
			grad.Color = ColorSequence.new(T.accent, T.accent2)
		end
	end)
	pressFx(b, 10)
	keep(b.MouseButton1Click:Connect(function()
		callback()
	end))
	if typeof(parent) == "Instance" and parent:IsA("ScrollingFrame") then
		place(parent, b)
	else
		b.Parent = parent
	end
	return b
end

local function dropdown(page, placeholder, onSelect)
	local HEAD, ITEM_H, GAP, MAXV = 40, 30, 3, 4
	local f = new("Frame", {
		Size = UDim2.new(1, 0, 0, HEAD),
		BorderSizePixel = 0,
		ClipsDescendants = true,
	})
	corner(f, 10)
	bindTheme(function(T)
		f.BackgroundColor3 = T.card
	end)
	local head = new("TextButton", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, HEAD),
		Text = "",
		AutoButtonColor = false,
		Parent = f,
	})
	local lbl = new("TextLabel", {
		Position = UDim2.new(0, 12, 0, 0),
		Size = UDim2.new(1, -44, 1, 0),
		BackgroundTransparency = 1,
		Text = placeholder,
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextColor3 = SUB,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = head,
	})
	local arrow = new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(18, 18),
		BackgroundTransparency = 1,
		Text = "v",
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		Parent = head,
	})
	local list = new("ScrollingFrame", {
		Position = UDim2.new(0, 8, 0, HEAD + 2),
		Size = UDim2.new(1, -16, 0, 0),
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Parent = f,
	})
	corner(list, 8)
	new("UIListLayout", { Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	new("UIPadding", {
		PaddingTop = UDim.new(0, 4),
		PaddingBottom = UDim.new(0, 4),
		PaddingLeft = UDim.new(0, 4),
		PaddingRight = UDim.new(0, 6),
		Parent = list,
	})

	local items, buttons, itemConns = {}, {}, {}
	local selected, isOpen, emptyLbl = nil, false, nil

	local function restyle()
		for i, b in ipairs(buttons) do
			local it = items[i]
			local sel = selected ~= nil and it ~= nil and it.value == selected.value
			b.BackgroundColor3 = sel and Theme.accent2 or Theme.card
		end
	end
	bindTheme(function(T)
		arrow.TextColor3 = T.accent
		list.BackgroundColor3 = T.bgBottom
		list.ScrollBarImageColor3 = T.accent
		restyle()
	end)

	local function layout(animate)
		local n = math.max(#items, 1)
		local lh = math.min(n, MAXV) * (ITEM_H + GAP) + 8
		local ti = animate and 0.2 or 0
		tween(f, ti, { Size = UDim2.new(1, 0, 0, isOpen and (HEAD + lh + 10) or HEAD) })
		tween(list, ti, { Size = UDim2.new(1, -16, 0, isOpen and lh or 0) })
		tween(arrow, ti, { Rotation = isOpen and 180 or 0 })
	end

	pressFx(head, 10)
	keep(head.MouseButton1Click:Connect(function()
		isOpen = not isOpen
		layout(true)
	end))

	local obj = {}
	function obj.SetItems(newItems)
		for _, c in ipairs(itemConns) do
			c:Disconnect()
		end
		table.clear(itemConns)
		for _, b in ipairs(buttons) do
			b:Destroy()
		end
		table.clear(buttons)
		if emptyLbl then
			emptyLbl:Destroy()
			emptyLbl = nil
		end
		items = newItems
		local stillThere = false
		for i, it in ipairs(items) do
			if selected ~= nil and it.value == selected.value then
				selected = it
				stillThere = true
			end
			local b = new("TextButton", {
				LayoutOrder = i,
				Size = UDim2.new(1, 0, 0, ITEM_H),
				Text = it.text,
				Font = Enum.Font.GothamMedium,
				TextSize = 12,
				TextColor3 = TEXT,
				TextTruncate = Enum.TextTruncate.AtEnd,
				AutoButtonColor = false,
				BorderSizePixel = 0,
				Parent = list,
			})
			corner(b, 6)
			buttons[i] = b
			table.insert(
				itemConns,
				b.MouseButton1Click:Connect(function()
					selected = it
					lbl.Text = it.text
					lbl.TextColor3 = TEXT
					restyle()
					isOpen = false
					layout(true)
					onSelect(it.value)
				end)
			)
		end
		if not stillThere then
			selected = nil
			lbl.Text = placeholder
			lbl.TextColor3 = SUB
		end
		if #items == 0 then
			emptyLbl = new("TextLabel", {
				Size = UDim2.new(1, 0, 0, ITEM_H),
				BackgroundTransparency = 1,
				Text = "No players",
				Font = Enum.Font.Gotham,
				TextSize = 12,
				TextColor3 = SUB,
				Parent = list,
			})
		end
		restyle()
		layout(true)
	end
	function obj.Select(value, silent)
		for _, it in ipairs(items) do
			if it.value == value then
				selected = it
				lbl.Text = it.text
				lbl.TextColor3 = TEXT
				restyle()
				if not silent then
					onSelect(value)
				end
				return
			end
		end
	end
	function obj.Get()
		return selected and selected.value or nil
	end
	place(page, f)
	return obj
end

-- tabs ------------------------------------------------------------------------
local tabs, activeTab, tabIndex = {}, nil, 0

local function styleTabs()
	for name, t in pairs(tabs) do
		local on = name == activeTab
		tween(t.button, 0.18, {
			BackgroundColor3 = on and Theme.accent or Theme.card,
			TextColor3 = on and WHITE or SUB,
		})
	end
end
bindTheme(function()
	styleTabs()
end)

local function selectTab(name)
	if activeTab == name then
		return
	end
	local old = activeTab and tabs[activeTab]
	activeTab = name
	if old then
		old.page.Visible = false
	end
	local t = tabs[name]
	t.page.Position = UDim2.fromOffset(18, 0)
	t.page.Visible = true
	tween(t.page, 0.24, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Quint)
	styleTabs()
end

local function createTab(name)
	tabIndex += 1
	local b = new("TextButton", {
		LayoutOrder = tabIndex,
		Size = UDim2.new(0, 0, 0, 28),
		AutomaticSize = Enum.AutomaticSize.X,
		Text = name,
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextColor3 = SUB,
		BackgroundColor3 = Theme.card,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Parent = tabBar,
	})
	new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), Parent = b })
	corner(b, 8)
	pressFx(b, 8)

	local page = new("ScrollingFrame", {
		Name = name .. "Page",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Visible = false,
		Parent = pageHolder,
	})
	bindTheme(function(T)
		page.ScrollBarImageColor3 = T.accent
	end)
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = page })
	new("UIPadding", {
		PaddingTop = UDim.new(0, 2),
		PaddingBottom = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 6),
		Parent = page,
	})
	tabs[name] = { button = b, page = page }
	keep(b.MouseButton1Click:Connect(function()
		selectTab(name)
	end))
	return page
end

-- confirm dialog --------------------------------------------------------------
local overlay = new("TextButton", {
	Name = "ConfirmOverlay",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 1,
	Text = "",
	AutoButtonColor = false,
	Visible = false,
	ZIndex = 50,
	Parent = main,
})
local dialog = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(264, 134),
	BorderSizePixel = 0,
	Parent = overlay,
})
corner(dialog, 12)
local dialogStroke = stroke(dialog, 1.2)
bindTheme(function(T)
	dialog.BackgroundColor3 = T.bgTop
	dialogStroke.Color = T.accent
end)
local dlgScale = new("UIScale", { Scale = 0.85, Parent = dialog })
local dlgTitle = new("TextLabel", {
	Position = UDim2.new(0, 14, 0, 10),
	Size = UDim2.new(1, -28, 0, 20),
	BackgroundTransparency = 1,
	Text = "",
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = TEXT,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = dialog,
})
local dlgMsg = new("TextLabel", {
	Position = UDim2.new(0, 14, 0, 32),
	Size = UDim2.new(1, -28, 0, 46),
	BackgroundTransparency = 1,
	Text = "",
	Font = Enum.Font.Gotham,
	TextSize = 12,
	TextColor3 = SUB,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	Parent = dialog,
})

local pendingYes, confirmToken = nil, 0
local function closeConfirm()
	confirmToken += 1
	local tk = confirmToken
	pendingYes = nil
	tween(overlay, 0.15, { BackgroundTransparency = 1 })
	tween(dlgScale, 0.15, { Scale = 0.85 })
	task.delay(0.17, function()
		if alive and confirmToken == tk then
			overlay.Visible = false
		end
	end)
end

local cancelBtn = button(dialog, "Cancel", "ghost", closeConfirm)
cancelBtn.Position = UDim2.new(0, 14, 1, -46)
cancelBtn.Size = UDim2.new(0.5, -20, 0, 34)
local yesBtn = button(dialog, "Confirm", "danger", function()
	local fn = pendingYes
	closeConfirm()
	if fn then
		fn()
	end
end)
yesBtn.Position = UDim2.new(0.5, 6, 1, -46)
yesBtn.Size = UDim2.new(0.5, -20, 0, 34)

local function openConfirm(title, msg, yesText, onYes)
	confirmToken += 1
	dlgTitle.Text = title
	dlgMsg.Text = msg
	yesBtn.Text = yesText
	pendingYes = onYes
	overlay.Visible = true
	overlay.BackgroundTransparency = 1
	dlgScale.Scale = 0.8
	tween(overlay, 0.18, { BackgroundTransparency = 0.45 })
	tween(dlgScale, 0.24, { Scale = 1 }, Enum.EasingStyle.Back)
end

-- window open / close -------------------------------------------------------
local windowOpen, openToken = false, 0
local function setWindow(open)
	if windowOpen == open then
		return
	end
	windowOpen = open
	openToken += 1
	local tk = openToken
	if open then
		root.Visible = true
		tween(main, 0.28, { GroupTransparency = 0 })
		tween(animScale, 0.34, { Scale = 1 }, Enum.EasingStyle.Back)
	else
		tween(main, 0.2, { GroupTransparency = 1 })
		tween(animScale, 0.2, { Scale = 0.86 })
		task.delay(0.22, function()
			if alive and openToken == tk and not windowOpen then
				root.Visible = false
			end
		end)
	end
end

makeDraggable(root, header, nil)

keep(minBtn.MouseButton1Click:Connect(function()
	setWindow(false)
	notify("Minimized", "Tap the N button to reopen.", nil, 2)
end))
keep(closeBtn.MouseButton1Click:Connect(function()
	openConfirm("Close NARA HUB?", "This unloads the hub and stops every feature. Use minimize to just hide it.", "Close", function()
		destroyAll()
	end)
end))

-- floating button
local fab = new("TextButton", {
	Name = "FloatingButton",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0, 34, 0.5, -70),
	Size = UDim2.fromOffset(46, 46),
	Text = "N",
	Font = Enum.Font.GothamBlack,
	TextSize = 20,
	TextColor3 = WHITE,
	AutoButtonColor = false,
	BackgroundColor3 = WHITE,
	BorderSizePixel = 0,
	Parent = gui,
})
corner(fab, 23)
stroke(fab, 1.5, WHITE, 0.55)
local fabGrad = new("UIGradient", { Rotation = 45, Parent = fab })
bindTheme(function(T)
	fabGrad.Color = ColorSequence.new(T.accent, T.accent2)
end)
local fabScale = new("UIScale", { Scale = 1, Parent = fab })
keep(fab.MouseButton1Down:Connect(function()
	tween(fabScale, 0.08, { Scale = 0.88 })
end))
keep(fab.InputEnded:Connect(function(input)
	if
		input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
	then
		tween(fabScale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
	end
end))
makeDraggable(fab, fab, function()
	setWindow(not windowOpen)
end)

keep(UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.RightShift then
		setWindow(not windowOpen)
	end
end))

-- character helpers ---------------------------------------------------------
local function getHumanoid()
	local c = LocalPlayer.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end
local function getHRP()
	local c = LocalPlayer.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

-- feature state -------------------------------------------------------------
local State = {
	speedOn = false,
	speed = 32,
	jumpOn = false,
	jump = 80,
	infJump = false,
	noclip = false,
	antiFling = false,
	espPlayers = false,
	espMurderer = false,
	espSheriff = false,
	espNames = false,
	espDist = false,
	gunAlert = false,
	roleAlert = false,
}
local defaults = { walk = 16, jump = 50 }

-- movement ------------------------------------------------------------------
local humConns = {}
local function clearHumConns()
	for _, c in ipairs(humConns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	table.clear(humConns)
end

local function applyMovement()
	local hum = getHumanoid()
	if not hum then
		return
	end
	if State.speedOn and hum.WalkSpeed ~= State.speed then
		hum.WalkSpeed = State.speed
	end
	if State.jumpOn then
		if not hum.UseJumpPower then
			hum.UseJumpPower = true
		end
		if hum.JumpPower ~= State.jump then
			hum.JumpPower = State.jump
		end
	end
end

local function hookHumanoid(hum)
	clearHumConns()
	defaults.walk = hum.WalkSpeed
	defaults.jump = hum.JumpPower
	table.insert(
		humConns,
		hum:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
			if State.speedOn then
				if hum.WalkSpeed ~= State.speed then
					hum.WalkSpeed = State.speed
				end
			else
				defaults.walk = hum.WalkSpeed
			end
		end)
	)
	table.insert(
		humConns,
		hum:GetPropertyChangedSignal("JumpPower"):Connect(function()
			if State.jumpOn then
				if hum.JumpPower ~= State.jump then
					hum.JumpPower = State.jump
				end
			else
				defaults.jump = hum.JumpPower
			end
		end)
	)
	applyMovement()
end

local function onCharacter(char)
	local hum = char:WaitForChild("Humanoid", 10)
	if hum and alive then
		hookHumanoid(hum)
	end
end
keep(LocalPlayer.CharacterAdded:Connect(onCharacter))
if LocalPlayer.Character then
	task.spawn(onCharacter, LocalPlayer.Character)
end

keep(UserInputService.JumpRequest:Connect(function()
	if not State.infJump then
		return
	end
	local hum = getHumanoid()
	if hum and hum.Health > 0 then
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
	end
end))

-- noclip --------------------------------------------------------------------
local noclipConn
local origCollide = setmetatable({}, { __mode = "k" })
local function setNoclip(on)
	State.noclip = on
	if noclipConn then
		noclipConn:Disconnect()
		noclipConn = nil
	end
	if on then
		noclipConn = RunService.Stepped:Connect(function()
			local char = LocalPlayer.Character
			if not char then
				return
			end
			for _, p in ipairs(char:GetDescendants()) do
				if p:IsA("BasePart") and p.CanCollide then
					origCollide[p] = true
					p.CanCollide = false
				end
			end
		end)
	else
		for p in pairs(origCollide) do
			if p and p.Parent then
				p.CanCollide = true
			end
		end
		table.clear(origCollide)
	end
end

-- anti fling (local only: protects your own character) ------------------------
local antiConns = {}
local othersCollide = setmetatable({}, { __mode = "k" })
local function setAntiFling(on)
	State.antiFling = on
	for _, c in ipairs(antiConns) do
		c:Disconnect()
	end
	table.clear(antiConns)
	if on then
		table.insert(
			antiConns,
			RunService.Heartbeat:Connect(function()
				local hrp = getHRP()
				if not hrp then
					return
				end
				local v = hrp.AssemblyLinearVelocity
				if Vector3.new(v.X, 0, v.Z).Magnitude > 150 or hrp.AssemblyAngularVelocity.Magnitude > 50 then
					hrp.AssemblyLinearVelocity = Vector3.zero
					hrp.AssemblyAngularVelocity = Vector3.zero
				end
			end)
		)
		local acc = 0
		table.insert(
			antiConns,
			RunService.Stepped:Connect(function(_, dt)
				acc += dt
				if acc < 0.15 then
					return
				end
				acc = 0
				for _, plr in ipairs(Players:GetPlayers()) do
					if plr ~= LocalPlayer and plr.Character then
						for _, p in ipairs(plr.Character:GetDescendants()) do
							if p:IsA("BasePart") and p.CanCollide then
								othersCollide[p] = true
								p.CanCollide = false
							end
						end
					end
				end
			end)
		)
	else
		for p in pairs(othersCollide) do
			if p and p.Parent then
				p.CanCollide = true
			end
		end
		table.clear(othersCollide)
	end
end

-- roles / esp -----------------------------------------------------------------
local roles = {}
local espData = {}

local function toolRole(container)
	if not container then
		return nil
	end
	for _, it in ipairs(container:GetChildren()) do
		if it:IsA("Tool") then
			local n = string.lower(it.Name)
			if string.find(n, "knife", 1, true) then
				return "Murderer"
			elseif string.find(n, "gun", 1, true) or string.find(n, "revolver", 1, true) then
				return "Sheriff"
			end
		end
	end
	return nil
end

local function detectRole(plr)
	return toolRole(plr.Character) or toolRole(plr:FindFirstChildOfClass("Backpack")) or "Innocent"
end

local function destroyEsp(plr)
	local d = espData[plr]
	if not d then
		return
	end
	if d.highlight then
		d.highlight:Destroy()
	end
	if d.billboard then
		d.billboard:Destroy()
	end
	espData[plr] = nil
end

local function ensureEsp(plr, char)
	local d = espData[plr]
	if d and d.char == char and d.highlight.Parent and d.billboard.Parent then
		return d
	end
	destroyEsp(plr)
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return nil
	end
	local hl = new("Highlight", {
		Name = "NaraESP",
		FillTransparency = 0.55,
		OutlineTransparency = 0,
		DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
		Adornee = char,
		Parent = char,
	})
	local bb = new("BillboardGui", {
		Name = "NaraTag",
		Adornee = hrp,
		AlwaysOnTop = true,
		Size = UDim2.fromOffset(150, 34),
		StudsOffset = Vector3.new(0, 3.3, 0),
		Parent = hrp,
	})
	local lbl = new("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextStrokeTransparency = 0.35,
		TextColor3 = WHITE,
		Text = "",
		Parent = bb,
	})
	d = { char = char, hrp = hrp, highlight = hl, billboard = bb, label = lbl }
	espData[plr] = d
	return d
end

local function updateEsp()
	local myHRP = getHRP()
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			local role = roles[plr] or "Innocent"
			local char = plr.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local roleOn = (role == "Murderer" and State.espMurderer) or (role == "Sheriff" and State.espSheriff)
			local show = char ~= nil and hum ~= nil and hum.Health > 0 and (State.espPlayers or roleOn)
			if show then
				local d = ensureEsp(plr, char)
				if d then
					local color = roleOn and ROLE_COLORS[role] or ROLE_COLORS.Innocent
					d.highlight.FillColor = color
					d.highlight.OutlineColor = color
					local text = ""
					if State.espNames then
						text = plr.DisplayName
					end
					if State.espDist and myHRP and d.hrp.Parent then
						local dist = math.floor((d.hrp.Position - myHRP.Position).Magnitude + 0.5)
						text = (text ~= "" and (text .. "\n") or "") .. "[" .. dist .. "m]"
					end
					d.label.Text = text
					d.label.TextColor3 = color
					d.billboard.Enabled = text ~= ""
				end
			else
				destroyEsp(plr)
			end
		end
	end
end

-- gun drop ------------------------------------------------------------------
local gunDrop = nil
local function gunPart(inst)
	if not inst or not inst.Parent then
		return nil
	end
	if inst:IsA("BasePart") then
		return inst
	end
	return inst:FindFirstChildWhichIsA("BasePart", true)
end

keep(workspace.DescendantAdded:Connect(function(inst)
	if inst.Name == "GunDrop" then
		gunDrop = inst
		if State.gunAlert then
			notify("Gun dropped", "The sheriff gun is on the ground.", "warn")
		end
	end
end))
keep(workspace.DescendantRemoving:Connect(function(inst)
	if inst == gunDrop then
		gunDrop = nil
	end
end))
do
	local existing = workspace:FindFirstChild("GunDrop", true)
	if existing then
		gunDrop = existing
	end
end

local function teleportToGun()
	local part = gunPart(gunDrop)
	local char = LocalPlayer.Character
	if not part then
		notify("No gun", "There is no dropped gun right now.", "error")
		return
	end
	if not char or not char:FindFirstChild("HumanoidRootPart") then
		notify("Not ready", "Your character is not loaded.", "error")
		return
	end
	char:PivotTo(part.CFrame * CFrame.new(0, 3, 0))
	notify("Teleported", "Moved to the dropped gun.", "success")
end

-- pages ---------------------------------------------------------------------
local pMurder = createTab("Murder")
local pChar = createTab("Character")
local pESP = createTab("ESP")
local pTP = createTab("Teleport")
local pSet = createTab("Settings")

-- Murder tab
section(pMurder, "Gun")
local gunRow = row(pMurder, "Gun status")
toggle(pMurder, "Gun Drop Alert", false, function(v)
	State.gunAlert = v
end)
button(pMurder, "Teleport To Dropped Gun", "accent", teleportToGun)
section(pMurder, "Players")
local aliveRow = row(pMurder, "Alive / Total")
section(pMurder, "Roles")
local myRoleRow = row(pMurder, "Your role")
local murdRow = row(pMurder, "Murderer")
local sherRow = row(pMurder, "Sheriff")
toggle(pMurder, "Alert When My Role Is Set", false, function(v)
	State.roleAlert = v
end)

-- Character tab
section(pChar, "Movement")
toggle(pChar, "Speed Boost", false, function(v)
	State.speedOn = v
	if v then
		applyMovement()
	else
		local hum = getHumanoid()
		if hum then
			hum.WalkSpeed = defaults.walk
		end
	end
end)
slider(pChar, "Walk Speed", 16, 120, State.speed, 1, "", function(v)
	State.speed = v
	if State.speedOn then
		applyMovement()
	end
end)
toggle(pChar, "Jump Boost", false, function(v)
	State.jumpOn = v
	if v then
		applyMovement()
	else
		local hum = getHumanoid()
		if hum then
			hum.JumpPower = defaults.jump
		end
	end
end)
slider(pChar, "Jump Power", 50, 200, State.jump, 5, "", function(v)
	State.jump = v
	if State.jumpOn then
		applyMovement()
	end
end)
toggle(pChar, "Infinite Jump", false, function(v)
	State.infJump = v
end)
section(pChar, "Physics")
toggle(pChar, "Noclip", false, function(v)
	setNoclip(v)
end)
toggle(pChar, "Anti-Fling", false, function(v)
	setAntiFling(v)
	notify("Anti-Fling", v and "Protection enabled." or "Protection disabled.", v and "success" or nil, 1.8)
end)

-- ESP tab
local function espChanged()
	task.spawn(function()
		pcall(updateEsp)
	end)
end
section(pESP, "Highlights")
toggle(pESP, "Player ESP", false, function(v)
	State.espPlayers = v
	espChanged()
end)
toggle(pESP, "Murderer ESP", false, function(v)
	State.espMurderer = v
	espChanged()
end)
toggle(pESP, "Sheriff ESP", false, function(v)
	State.espSheriff = v
	espChanged()
end)
section(pESP, "Labels")
toggle(pESP, "Show Names", false, function(v)
	State.espNames = v
	espChanged()
end)
toggle(pESP, "Show Distance", false, function(v)
	State.espDist = v
	espChanged()
end)
row(pESP, "Murderer / Sheriff")("Red / Blue", TEXT)

-- Teleport tab
section(pTP, "Player Teleport")
local playerDD = dropdown(pTP, "Select a player", function() end)
button(pTP, "Teleport", "accent", function()
	local target = playerDD.Get()
	if not target or not target.Parent then
		notify("No target", "Pick a player first.", "error")
		return
	end
	local tChar = target.Character
	local tHRP = tChar and tChar:FindFirstChild("HumanoidRootPart")
	local myChar = LocalPlayer.Character
	if not tHRP or not myChar or not myChar:FindFirstChild("HumanoidRootPart") then
		notify("Failed", "Character not loaded.", "error")
		return
	end
	myChar:PivotTo(tHRP.CFrame * CFrame.new(0, 0, 3))
	notify("Teleported", "Moved to " .. target.DisplayName .. ".", "success")
end)

local function refreshPlayers(leaving)
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and p ~= leaving then
			table.insert(list, { text = p.DisplayName .. " (@" .. p.Name .. ")", value = p })
		end
	end
	table.sort(list, function(a, b)
		return string.lower(a.text) < string.lower(b.text)
	end)
	playerDD.SetItems(list)
end
refreshPlayers(nil)
keep(Players.PlayerAdded:Connect(function()
	refreshPlayers(nil)
end))
keep(Players.PlayerRemoving:Connect(function(p)
	destroyEsp(p)
	roles[p] = nil
	refreshPlayers(p)
end))

-- Settings tab
section(pSet, "Interface")
local scaleSlider = slider(pSet, "UI Size", 60, 130, settings.scale * 100, 5, "%", function(v)
	settings.scale = v / 100
	updateScale()
end)
local themeDD = dropdown(pSet, "Theme", function(name)
	applyTheme(name)
end)
do
	local list = {}
	for _, n in ipairs(ThemeOrder) do
		table.insert(list, { text = n, value = n })
	end
	themeDD.SetItems(list)
	themeDD.Select(settings.theme, true)
end
local transSlider = slider(pSet, "Transparency", 0, 50, settings.transparency * 100, 1, "%", function(v)
	settings.transparency = v / 100
	body.BackgroundTransparency = settings.transparency
end)
section(pSet, "Actions")
button(pSet, "Reset Settings", "ghost", function()
	scaleSlider.Set(DEFAULT_SETTINGS.scale * 100)
	transSlider.Set(DEFAULT_SETTINGS.transparency * 100)
	themeDD.Select(DEFAULT_SETTINGS.theme)
	notify("Settings reset", "Interface settings restored.", "success", 1.8)
end)
button(pSet, "Destroy UI", "danger", function()
	openConfirm("Destroy NARA HUB?", "Everything is removed and all features stop.", "Destroy", function()
		destroyAll()
	end)
end)

-- refresh loop (roles, info, esp) -----------------------------------------------
local lastMyRole = nil
local function refreshLoop()
	for _, plr in ipairs(Players:GetPlayers()) do
		roles[plr] = detectRole(plr)
	end

	local murd, sher
	local aliveN, total = 0, 0
	for _, plr in ipairs(Players:GetPlayers()) do
		total += 1
		local role = roles[plr]
		if role == "Murderer" then
			murd = plr
		elseif role == "Sheriff" then
			sher = plr
		end
		local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then
			aliveN += 1
		end
	end

	local myRole = roles[LocalPlayer] or "Innocent"
	local roundSeen = murd ~= nil or sher ~= nil
	if myRole == "Innocent" and not roundSeen then
		myRole = "Waiting"
	end
	myRoleRow(myRole, ROLE_COLORS[myRole] or TEXT)
	murdRow(murd and murd.DisplayName or "Hidden", murd and ROLE_COLORS.Murderer or SUB)
	sherRow(sher and sher.DisplayName or "Hidden", sher and ROLE_COLORS.Sheriff or SUB)
	aliveRow(aliveN .. " / " .. total)
	if gunPart(gunDrop) then
		gunRow("Dropped", KIND_COLORS.warn)
	elseif sher then
		gunRow("Held by " .. sher.DisplayName, ROLE_COLORS.Sheriff)
	else
		gunRow("Not seen", SUB)
	end

	if State.roleAlert and myRole ~= lastMyRole and (myRole == "Murderer" or myRole == "Sheriff") then
		notify("Role assigned", "You are the " .. myRole .. ".", "success")
	end
	lastMyRole = myRole

	if State.espPlayers or State.espMurderer or State.espSheriff or next(espData) ~= nil then
		updateEsp()
	end
end

task.spawn(function()
	while alive do
		pcall(refreshLoop)
		task.wait(0.25)
	end
end)

-- destroy -------------------------------------------------------------------
destroyAll = function()
	if not alive then
		return
	end
	alive = false
	setNoclip(false)
	setAntiFling(false)
	pcall(function()
		local hum = getHumanoid()
		if hum then
			if State.speedOn then
				hum.WalkSpeed = defaults.walk
			end
			if State.jumpOn then
				hum.JumpPower = defaults.jump
			end
		end
	end)
	clearHumConns()
	for plr in pairs(espData) do
		destroyEsp(plr)
	end
	for _, c in ipairs(connections) do
		pcall(function()
			c:Disconnect()
		end)
	end
	table.clear(connections)
	table.clear(themeBinders)
	if env.NARA_HUB_MM2_DESTROY == destroyAll then
		env.NARA_HUB_MM2_DESTROY = nil
	end
	gui:Destroy()
end
env.NARA_HUB_MM2_DESTROY = destroyAll

-- start ---------------------------------------------------------------------
selectTab("Murder")
updateScale()
task.defer(function()
	if not alive then
		return
	end
	updateScale()
	setWindow(true)
	notify("NARA HUB", "Loaded. Tap N to hide or show.", "success", 3)
end)
