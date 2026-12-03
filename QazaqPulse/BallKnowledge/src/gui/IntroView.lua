-- IntroView · карточка представления раунда перед началом таймера

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UI = ReplicatedStorage:WaitForChild("BallKnowledge"):WaitForChild("UI")

local Theme = require(UI:WaitForChild("Theme"))
local Create = require(UI:WaitForChild("Create"))
local Components = require(UI:WaitForChild("Components"))

local C = Theme.Color

local IntroView = {}

function IntroView.new(root: Frame)
	local self = {}

	local card = Components.card("light", {
		Name = "IntroCard",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.48, 0),
		Size = UDim2.new(0.9, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ZIndex = 10,
		Parent = root,
	})
	Create("UISizeConstraint", { MaxSize = Vector2.new(600, 500), Parent = card })
	Components.padding(card, 32, 28)
	Components.list(card, Enum.FillDirection.Vertical, 14, {
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	})

	-- Верхняя строка: раунд · категория · закрытый список (опционально)
	local metaRow = Create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 26),
		LayoutOrder = 1,
		Parent = card,
	})
	Components.list(metaRow, Enum.FillDirection.Horizontal, 8, {
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
	})

	local roundPill = Create("Frame", {
		BackgroundColor3 = C.Ink,
		BackgroundTransparency = 0.08,
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 26),
		LayoutOrder = 1,
		Parent = metaRow,
	})
	Components.corner(roundPill, Theme.Radius.Pill)
	Components.padding(roundPill, 12, 0)
	local roundText = Components.label({
		Text = "РАУНД 1 / 6",
		FontFace = Theme.Font.ExtraBold,
		TextSize = 11,
		TextColor3 = C.Snow,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = roundPill,
	})

	local catPill = Create("Frame", {
		BackgroundColor3 = C.Ink,
		BackgroundTransparency = 0.9,
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 26),
		LayoutOrder = 2,
		Parent = metaRow,
	})
	Components.corner(catPill, Theme.Radius.Pill)
	Components.padding(catPill, 12, 0)
	local catText = Components.label({
		Text = "КАТЕГОРИЯ",
		FontFace = Theme.Font.Bold,
		TextSize = 11,
		TextColor3 = C.Ink,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = catPill,
	})

	local strictPill = Create("Frame", {
		BackgroundColor3 = C.Ink,
		BackgroundTransparency = 0.9,
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 26),
		Visible = false,
		LayoutOrder = 3,
		Parent = metaRow,
	})
	Components.corner(strictPill, Theme.Radius.Pill)
	Components.padding(strictPill, 10, 0)
	Components.label({
		Text = "ТОЧНЫЙ СПИСОК",
		FontFace = Theme.Font.SemiBold,
		TextSize = 11,
		TextColor3 = C.Muted,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = strictPill,
	})

	-- Главный вопрос
	local promptLabel = Components.label({
		Text = "",
		FontFace = Theme.Font.ExtraBold,
		TextSize = 30,
		TextColor3 = C.Ink,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		LayoutOrder = 2,
		Parent = card,
	})

	-- Подсказка
	local hintLabel = Components.label({
		Text = "",
		FontFace = Theme.Font.Medium,
		TextSize = 15,
		TextColor3 = C.Muted,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		Visible = false,
		LayoutOrder = 3,
		Parent = card,
	})

	-- Полоса прогресса до старта ввода
	local barTrack = Create("Frame", {
		BackgroundColor3 = C.Ink,
		BackgroundTransparency = 0.88,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 4),
		LayoutOrder = 4,
		Parent = card,
	})
	Components.corner(barTrack, Theme.Radius.Pill)
	local barFill = Create("Frame", {
		BackgroundColor3 = C.Ink,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = barTrack,
	})
	Components.corner(barFill, Theme.Radius.Pill)

	local presenter = Components.presenter(card, { offset = Vector2.new(0, 20), scaleFrom = 0.93 })

	function self.show(state)
		roundText.Text = string.format("РАУНД %d / %d", state.round or 1, state.totalRounds or 1)
		catText.Text = string.upper(state.category or "")
		strictPill.Visible = state.strict == true
		promptLabel.Text = state.prompt or ""
		local hint = state.hint
		if type(hint) == "string" and hint ~= "" then
			hintLabel.Text = hint
			hintLabel.Visible = true
		else
			hintLabel.Visible = false
		end
		barFill.Size = UDim2.fromScale(1, 1)
		presenter.show()
	end

	function self.setProgress(alpha: number)
		barFill.Size = UDim2.fromScale(math.clamp(alpha, 0, 1), 1)
	end

	function self.hide()
		presenter.hide()
	end

	return self
end

return IntroView
