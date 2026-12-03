-- Components · базовые строительные блоки интерфейса

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local Theme = require(script.Parent:WaitForChild("Theme"))
local Spring = require(script.Parent:WaitForChild("Spring"))
local Create = require(script.Parent:WaitForChild("Create"))
local Sound = require(script.Parent:WaitForChild("Sound"))
local Tiers = require(script.Parent.Parent:WaitForChild("Tiers"))

local C = Theme.Color
local A = Theme.Alpha

local Components = {}

-- ─────────────────────────────────────────────────────────────────────────────
-- Примитивы
-- ─────────────────────────────────────────────────────────────────────────────

function Components.corner(parent: Instance, radius: UDim?)
	return Create("UICorner", { CornerRadius = radius or Theme.Radius.Card, Parent = parent })
end

function Components.stroke(parent: Instance, color: Color3?, transparency: number?)
	return Create("UIStroke", {
		Color = color or C.Ink,
		Transparency = transparency or A.StrokeLight,
		Thickness = Theme.StrokeThickness,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

function Components.padding(parent: Instance, x: number, y: number?)
	return Create("UIPadding", {
		PaddingLeft = UDim.new(0, x),
		PaddingRight = UDim.new(0, x),
		PaddingTop = UDim.new(0, y or x),
		PaddingBottom = UDim.new(0, y or x),
		Parent = parent,
	})
end

function Components.list(parent: Instance, direction: Enum.FillDirection, gap: number, props: { [string]: any }?)
	local l = Create("UIListLayout", {
		FillDirection = direction,
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = parent,
	})
	if props then
		for k, v in pairs(props) do
			(l :: any)[k] = v
		end
	end
	return l
end

-- Текст: по умолчанию тёмный Montserrat на прозрачном фоне
function Components.label(props: { [any]: any })
	local defaults = {
		BackgroundTransparency = 1,
		FontFace = Theme.Font.SemiBold,
		TextColor3 = C.Ink,
		TextSize = Theme.Size.Body,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		Size = UDim2.new(1, 0, 0, 20),
		RichText = false,
	}
	for k, v in pairs(props) do
		defaults[k] = v
	end
	return Create("TextLabel", defaults)
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Карточки
--   "light" — молочная #F4F5F8 (90 %) с тёмным текстом
--   "dark"  — дымчатый графит #14161D с белым текстом
--   "glass" — белое стекло 10 % поверх затемнения
-- ─────────────────────────────────────────────────────────────────────────────

function Components.card(variant: string, props: { [any]: any }?)
	local bg, alpha, strokeColor, strokeAlpha
	if variant == "dark" then
		bg, alpha, strokeColor, strokeAlpha = C.Ink, A.Dark, C.White, A.StrokeDark
	elseif variant == "glass" then
		bg, alpha, strokeColor, strokeAlpha = C.White, A.Glass, C.White, A.StrokeDark
	else
		bg, alpha, strokeColor, strokeAlpha = C.Paper, A.Card, C.Ink, A.StrokeLight
	end
	local radius = Theme.Radius.Card
	local defaults: { [any]: any } = {
		BackgroundColor3 = bg,
		BackgroundTransparency = alpha,
		BorderSizePixel = 0,
	}
	if props then
		for k, v in pairs(props) do
			if k == "Radius" then
				radius = v
			else
				defaults[k] = v
			end
		end
	end
	local frame = Create("Frame", defaults)
	Components.corner(frame, radius)
	Components.stroke(frame, strokeColor, strokeAlpha)
	return frame
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Тактильные кнопки (пружины iOS)
-- ─────────────────────────────────────────────────────────────────────────────

function Components.pressable(button: GuiButton, opts: { hover: number?, press: number?, silent: boolean? }?)
	local scale = button:FindFirstChildOfClass("UIScale") or Create("UIScale", { Parent = button })
	local spring = Spring.new(1, Theme.Spring.Snappy, function(v)
		scale.Scale = v
	end)
	local hovering, pressing = false, false
	local hoverScale = (opts and opts.hover) or 1.03
	local pressScale = (opts and opts.press) or 0.94

	local function update()
		if pressing then
			spring:to(pressScale)
		elseif hovering then
			spring:to(hoverScale)
		else
			spring:to(1)
		end
	end

	button.MouseEnter:Connect(function()
		hovering = true
		if button.Active then
			Sound.play("hover")
		end
		update()
	end)
	button.MouseLeave:Connect(function()
		hovering = false
		pressing = false
		update()
	end)
	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			pressing = true
			update()
		end
	end)
	button.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			pressing = false
			if input.UserInputType == Enum.UserInputType.Touch then
				hovering = false
			end
			update()
			spring:impulse(1.4) -- отскок при отпускании
		end
	end)
	if not (opts and opts.silent) then
		button.Activated:Connect(function()
			Sound.play("click")
		end)
	end
	button.Destroying:Once(function()
		spring:destroy()
	end)
	return spring
end

-- style: "primary" (тёмная), "light" (белая), "ghost" (контурная на тёмном)
function Components.button(text: string, style: string, props: { [any]: any }?)
	local bg, fg, alpha, strokeColor, strokeAlpha
	if style == "light" then
		bg, fg, alpha, strokeColor, strokeAlpha = C.White, C.Ink, 0, C.Ink, A.StrokeLight
	elseif style == "ghost" then
		bg, fg, alpha, strokeColor, strokeAlpha = C.White, C.Snow, 1, C.White, 0.7
	else
		bg, fg, alpha, strokeColor, strokeAlpha = C.Ink, C.Snow, 0, C.Ink, 1
	end
	local defaults: { [any]: any } = {
		Text = text,
		FontFace = Theme.Font.Bold,
		TextSize = 15,
		TextColor3 = fg,
		BackgroundColor3 = bg,
		BackgroundTransparency = alpha,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(120, 44),
	}
	if props then
		for k, v in pairs(props) do
			defaults[k] = v
		end
	end
	local b = Create("TextButton", defaults)
	Components.corner(b, Theme.Radius.Pill)
	Components.stroke(b, strokeColor, strokeAlpha)
	Components.pressable(b)
	return b
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Тиры
-- ─────────────────────────────────────────────────────────────────────────────

-- Анимация градиента «Cooked» (рубин → золото), один цикл на все градиенты
local animatedGradients: { [UIGradient]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local gradientConn: RBXScriptConnection? = nil

local function animateGradient(g: UIGradient)
	animatedGradients[g] = true
	if gradientConn then return end
	gradientConn = RunService.RenderStepped:Connect(function()
		local t = os.clock()
		local any = false
		for grad in pairs(animatedGradients) do
			if grad.Parent then
				any = true
				grad.Rotation = (t * 60) % 360
			else
				animatedGradients[grad] = nil
			end
		end
		if not any and gradientConn then
			gradientConn:Disconnect()
			gradientConn = nil
		end
	end)
end

function Components.cookedGradient(parent: Instance, animated: boolean?)
	local g = Create("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Tiers.get(8).color),
			ColorSequenceKeypoint.new(1, Tiers.get(8).color2 :: Color3),
		}),
		Rotation = 20,
		Parent = parent,
	})
	if animated then
		animateGradient(g)
	end
	return g
end

-- Плашка тира. tier = 0 → «Нет ответа», flag "miss"/"junk" → «Мимо»
function Components.tierPill(tier: number, flag: string?, props: { [any]: any }?)
	local label, color
	if tier <= 0 then
		label, color = Tiers.NO_ANSWER_LABEL, C.Muted
	elseif flag == "miss" or flag == "junk" then
		label, color = Tiers.MISS_LABEL, Tiers.get(1).color
	else
		local t = Tiers.get(tier)
		label, color = t.name, t.color
	end

	local defaults: { [any]: any } = {
		BackgroundColor3 = color,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 26),
	}
	if props then
		for k, v in pairs(props) do
			defaults[k] = v
		end
	end
	local pill = Create("Frame", defaults)
	Components.corner(pill, Theme.Radius.Pill)
	Create("UIPadding", { PaddingLeft = UDim.new(0, 11), PaddingRight = UDim.new(0, 11), Parent = pill })
	Components.label({
		Name = "Label",
		Text = string.upper(label),
		FontFace = Theme.Font.ExtraBold,
		TextSize = 12,
		TextColor3 = C.White,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = pill,
	})
	if tier == 8 and not flag then
		pill.BackgroundColor3 = C.White
		Components.cookedGradient(pill, true)
	end
	return pill
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Аватар
-- ─────────────────────────────────────────────────────────────────────────────

local thumbCache: { [number]: string } = {}

function Components.avatar(userId: number, size: number, props: { [any]: any }?)
	local defaults: { [any]: any } = {
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = C.Ink,
		BackgroundTransparency = 0.88,
		BorderSizePixel = 0,
		Image = thumbCache[userId] or "",
		ScaleType = Enum.ScaleType.Crop,
	}
	if props then
		for k, v in pairs(props) do
			defaults[k] = v
		end
	end
	local img = Create("ImageLabel", defaults)
	Components.corner(img, Theme.Radius.Pill)
	if not thumbCache[userId] and userId > 0 then
		task.spawn(function()
			local ok, content = pcall(function()
				return Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
			end)
			if ok and content then
				thumbCache[userId] = content
				if img.Parent then
					img.Image = content
				end
			end
		end)
	end
	return img
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Fader: плавное исчезновение целой ветки без CanvasGroup
--   (запоминает «базовые» прозрачности, работает с AutomaticSize)
-- ─────────────────────────────────────────────────────────────────────────────

local FADE_PROPS: { [string]: { string } } = {
	Frame = { "BackgroundTransparency" },
	TextLabel = { "BackgroundTransparency", "TextTransparency" },
	TextButton = { "BackgroundTransparency", "TextTransparency" },
	TextBox = { "BackgroundTransparency", "TextTransparency" },
	ImageLabel = { "BackgroundTransparency", "ImageTransparency" },
	ImageButton = { "BackgroundTransparency", "ImageTransparency" },
	ScrollingFrame = { "BackgroundTransparency", "ScrollBarImageTransparency" },
	UIStroke = { "Transparency" },
}

function Components.fader(root: Instance, static: boolean?)
	local bases: { [Instance]: { [string]: number } } = {}
	local current = 0

	local function apply(inst: Instance)
		local b = bases[inst]
		if not b then return end
		for prop, base in pairs(b) do
			(inst :: any)[prop] = base + (1 - base) * current
		end
	end

	local function track(inst: Instance)
		local props = FADE_PROPS[inst.ClassName]
		if not props or bases[inst] then return end
		local b = {}
		for _, p in ipairs(props) do
			b[p] = (inst :: any)[p]
		end
		bases[inst] = b
		apply(inst)
	end

	track(root)
	for _, d in ipairs(root:GetDescendants()) do
		track(d)
	end
	if not static then
		root.DescendantAdded:Connect(track)
	end
	root.DescendantRemoving:Connect(function(d)
		bases[d] = nil
	end)

	local self = {}
	-- f: 0 = полностью видно, 1 = полностью скрыто
	function self.set(f: number)
		current = math.clamp(f, 0, 1)
		for inst in pairs(bases) do
			apply(inst)
		end
	end
	-- обновить базу (если свойство поменяли в коде, пока элемент виден)
	function self.rebase(inst: Instance, prop: string, value: number)
		if bases[inst] then
			bases[inst][prop] = value
			apply(inst)
		else
			(inst :: any)[prop] = value
		end
	end
	return self
end

-- ─────────────────────────────────────────────────────────────────────────────
-- «Сцена» — контейнер с пружинами появления: fade + scale + сдвиг
-- ─────────────────────────────────────────────────────────────────────────────

function Components.presenter(frame: GuiObject, opts: { offset: Vector2?, scaleFrom: number?, spring: any?, static: boolean? }?)
	local scale = frame:FindFirstChildOfClass("UIScale") or Create("UIScale", { Parent = frame })
	-- static = true: элементы, добавленные позже (строки списков), этим fader'ом не затрагиваются
	local fader = Components.fader(frame, opts and opts.static)
	local basePos = frame.Position
	local offset = (opts and opts.offset) or Vector2.new(0, 18)
	local scaleFrom = (opts and opts.scaleFrom) or 0.94
	local springOpts = (opts and opts.spring) or Theme.Spring.Bouncy
	local shown = false

	local fadeSpring = Spring.new(1, Theme.Spring.Smooth, function(v)
		fader.set(v)
		frame.Visible = v < 0.995 or shown
	end)
	local scaleSpring = Spring.new(scaleFrom, springOpts, function(v)
		scale.Scale = v
	end)
	local posSpring = Spring.new(Vector2.zero + offset, springOpts, function(v)
		frame.Position = basePos + UDim2.fromOffset(v.X, v.Y)
	end)
	frame.Visible = false

	local self = { fader = fader }
	function self.show(instant: boolean?)
		shown = true
		frame.Visible = true
		if instant then
			fadeSpring:snap(0)
			scaleSpring:snap(1)
			posSpring:snap(Vector2.zero)
		else
			fadeSpring:to(0)
			scaleSpring:to(1)
			posSpring:to(Vector2.zero)
		end
	end
	function self.hide(instant: boolean?)
		shown = false
		if instant then
			fadeSpring:snap(1)
			scaleSpring:snap(scaleFrom)
			posSpring:snap(offset)
			frame.Visible = false
		else
			fadeSpring:to(1)
			scaleSpring:to(0.97)
			posSpring:to(offset * 0.5)
		end
	end
	function self.isShown()
		return shown
	end
	function self.setBasePosition(p: UDim2)
		basePos = p
		local v = posSpring:get()
		frame.Position = basePos + UDim2.fromOffset(v.X, v.Y)
	end
	function self.nudge(scaleVelocity: number)
		scaleSpring:impulse(scaleVelocity)
	end
	return self
end

return Components
