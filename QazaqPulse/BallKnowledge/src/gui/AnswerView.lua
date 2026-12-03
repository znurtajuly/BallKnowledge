-- AnswerView · поле ввода ответа + «Вы имели в виду?» (опечатки и переводы)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("BallKnowledge")
local Config = require(Shared:WaitForChild("Config"))
local AnswerMatcher = require(Shared:WaitForChild("AnswerMatcher"))
local UI = Shared:WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme"))
local Spring = require(UI:WaitForChild("Spring"))
local Create = require(UI:WaitForChild("Create"))
local Components = require(UI:WaitForChild("Components"))
local Sound = require(UI:WaitForChild("Sound"))

local C = Theme.Color

local AnswerView = {}

local function trim(s: string): string
	return (string.gsub(string.gsub(s, "^%s+", ""), "%s+$", ""))
end

function AnswerView.new(root: Frame, ctx)
	local self = {}

	-- Док внизу экрана (сцена остаётся открытой)
	local dock = Create("Frame", {
		Name = "AnswerDock",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -28),
		Size = UDim2.new(0.92, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ZIndex = 10,
		Parent = root,
	})
	Create("UISizeConstraint", { MaxSize = Vector2.new(620, 460), Parent = dock })

	-- ── Плашка «Вы имели в виду: [Горный козёл]?» над полем ввода ───────────
	local suggestWrap = Create("Frame", {
		Name = "SuggestWrap",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, -10),
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ZIndex = 12,
		Parent = dock,
	})

	local suggestCard = Components.card("dark", {
		Name = "SuggestCard",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Radius = Theme.Radius.Inner,
		Parent = suggestWrap,
	})
	Components.padding(suggestCard, 14, 10)

	local suggestInner = Create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 32),
		Parent = suggestCard,
	})

	-- Текст слева (2 отдельных label, чтобы спецсимволы не ломали RichText)
	local suggestTextGroup = Create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -138, 1, 0),
		ClipsDescendants = true,
		Parent = suggestInner,
	})
	Components.list(suggestTextGroup, Enum.FillDirection.Horizontal, 0, {
		VerticalAlignment = Enum.VerticalAlignment.Center,
	})
	Components.label({
		Text = "Вы имели в виду: ",
		FontFace = Theme.Font.Medium,
		TextSize = 14,
		TextColor3 = C.MutedDark,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		LayoutOrder = 1,
		Parent = suggestTextGroup,
	})
	local suggestWordLabel = Components.label({
		Text = "",
		FontFace = Theme.Font.ExtraBold,
		TextSize = 14,
		TextColor3 = C.Snow,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		LayoutOrder = 2,
		Parent = suggestTextGroup,
	})
	Components.label({
		Text = "?",
		FontFace = Theme.Font.Medium,
		TextSize = 14,
		TextColor3 = C.MutedDark,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		LayoutOrder = 3,
		Parent = suggestTextGroup,
	})

	local suggestButtons = Create("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(130, 32),
		BackgroundTransparency = 1,
		Parent = suggestInner,
	})
	Components.list(suggestButtons, Enum.FillDirection.Horizontal, 8, {
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center,
	})

	local yesBtn = Components.button("Да", "light", {
		Size = UDim2.fromOffset(60, 32),
		TextSize = 13,
		LayoutOrder = 1,
		Parent = suggestButtons,
	})
	local noBtn = Components.button("Нет", "ghost", {
		Size = UDim2.fromOffset(60, 32),
		TextSize = 13,
		LayoutOrder = 2,
		Parent = suggestButtons,
	})

	local suggestPresenter = Components.presenter(suggestCard, {
		offset = Vector2.new(0, 12),
		scaleFrom = 0.95,
		spring = Theme.Spring.Bouncy,
	})

	-- ── Основная карточка ответа ─────────────────────────────────────────────
	local card = Components.card("light", {
		Name = "AnswerCard",
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = dock,
	})
	Components.padding(card, 20, 18)
	Components.list(card, Enum.FillDirection.Vertical, 12)

	-- Пружина горизонтальной «дрожи» при ошибке
	local shakeSpring = Spring.new(0, { response = 0.22, damping = 0.45 }, function(x)
		card.Position = UDim2.fromOffset(x, 0)
	end)

	-- Шапка: вопрос + счётчик «Ответили: N / M»
	local header = Create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 1,
		Parent = card,
	})
	local promptLabel = Components.label({
		Text = "",
		FontFace = Theme.Font.Bold,
		TextSize = 17,
		TextColor3 = C.Ink,
		TextWrapped = true,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, -138, 0, 0),
		Parent = header,
	})
	local progressPill = Create("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		BackgroundColor3 = C.Ink,
		BackgroundTransparency = 0.91,
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 26),
		Parent = header,
	})
	Components.corner(progressPill, Theme.Radius.Pill)
	Components.padding(progressPill, 10, 0)
	local progressLabel = Components.label({
		Text = "Ответили: 0 / 1",
		FontFace = Theme.Font.SemiBold,
		TextSize = 12,
		TextColor3 = C.Muted,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		Parent = progressPill,
	})

	-- Полоска таймера
	local timerTrack = Create("Frame", {
		BackgroundColor3 = C.Ink,
		BackgroundTransparency = 0.9,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 4),
		LayoutOrder = 2,
		Parent = card,
	})
	Components.corner(timerTrack, Theme.Radius.Pill)
	local timerFill = Create("Frame", {
		BackgroundColor3 = C.Ink,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = timerTrack,
	})
	Components.corner(timerFill, Theme.Radius.Pill)

	-- Строка ввода (скрывается после отправки)
	local inputRow = Create("Frame", {
		Name = "InputRow",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 48),
		LayoutOrder = 3,
		Parent = card,
	})

	local inputBox = Create("Frame", {
		BackgroundColor3 = C.Field,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Size = UDim2.new(1, -132, 1, 0),
		Parent = inputRow,
	})
	Components.corner(inputBox, Theme.Radius.Inner)
	local inputStroke = Components.stroke(inputBox, C.Ink, Theme.Alpha.StrokeLight)

	local textBox = Create("TextBox", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(14, 0),
		Size = UDim2.new(1, -64, 1, 0),
		Text = "",
		PlaceholderText = "Введите ответ...",
		PlaceholderColor3 = C.Muted,
		FontFace = Theme.Font.SemiBold,
		TextSize = 16,
		TextColor3 = C.Ink,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
		Parent = inputBox,
	})

	local countLabel = Components.label({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(44, 20),
		Text = "0/" .. tostring(Config.MAX_ANSWER_LENGTH),
		FontFace = Theme.Font.Medium,
		TextSize = 12,
		TextColor3 = C.Muted,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = inputBox,
	})

	local submitBtn = Components.button("Ответить", "primary", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(122, 48),
		Parent = inputRow,
	})

	-- Строка «Ответ принят» (показывается после отправки)
	local submittedRow = Create("Frame", {
		Name = "SubmittedRow",
		BackgroundColor3 = C.White,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 48),
		Visible = false,
		LayoutOrder = 4,
		Parent = card,
	})
	Components.corner(submittedRow, Theme.Radius.Inner)
	Components.stroke(submittedRow, C.Ink, Theme.Alpha.StrokeLight)
	Components.padding(submittedRow, 14, 0)

	local submittedText = Components.label({
		Text = "",
		FontFace = Theme.Font.ExtraBold,
		TextSize = 16,
		TextColor3 = C.Ink,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = UDim2.new(1, -128, 1, 0),
		Parent = submittedRow,
	})
	Components.label({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(120, 24),
		Text = "Ждём остальных...",
		FontFace = Theme.Font.Medium,
		TextSize = 12,
		TextColor3 = C.Muted,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = submittedRow,
	})

	local dockPresenter = Components.presenter(card, { offset = Vector2.new(0, 24), scaleFrom = 0.95 })

	-- ── Состояние ввода и подсказок ──────────────────────────────────────────
	local active = false
	local submitted = false
	local sending = false
	local requestSeq = 0
	local ignoreNextChange = false
	local currentSuggestion: { canonical: string, kind: string }? = nil
	local declinedCanonical: string? = nil
	local declinedForInputKey: string? = nil

	local function hideSuggest()
		currentSuggestion = nil
		suggestPresenter.hide()
	end

	local function showSuggest(sug: { canonical: string, kind: string })
		currentSuggestion = sug
		suggestWordLabel.Text = sug.canonical
		suggestPresenter.show()
		Sound.play("pop")
	end

	local function updateCounter(text: string)
		local len = utf8.len(text) or #text
		countLabel.Text = string.format("%d/%d", len, Config.MAX_ANSWER_LENGTH)
		countLabel.TextColor3 = (len > Config.MAX_ANSWER_LENGTH) and C.Danger or C.Muted
	end

	local function setSubmittedUI(displayText: string)
		submitted = true
		sending = false
		hideSuggest()
		inputRow.Visible = false
		submittedRow.Visible = true
		submittedText.Text = "Принято: " .. displayText
		textBox:ReleaseFocus()
	end

	local function shakeError(reason: string?)
		Sound.play("error")
		shakeSpring:snap(0)
		shakeSpring:impulse(420)
		if reason and ctx.toast then
			ctx.toast(reason)
		end
	end

	local function trySubmit()
		if not active or submitted or sending then return end
		local text = trim(textBox.Text)
		local len = utf8.len(text)
		if not len or len == 0 then
			shakeError("Введите ответ")
			return
		end
		if len > Config.MAX_ANSWER_LENGTH then
			shakeError("Максимум " .. tostring(Config.MAX_ANSWER_LENGTH) .. " символов")
			return
		end
		sending = true
		local activeDeclined = nil
		if declinedCanonical and declinedForInputKey == AnswerMatcher.key(text) then
			activeDeclined = declinedCanonical
		end
		ctx.submit(text, activeDeclined)
	end

	textBox.Focused:Connect(function()
		dockPresenter.fader.rebase(inputStroke, "Transparency", 0.35)
	end)
	textBox.FocusLost:Connect(function(enterPressed)
		dockPresenter.fader.rebase(inputStroke, "Transparency", Theme.Alpha.StrokeLight)
		if enterPressed then
			trySubmit()
		end
	end)

	submitBtn.Activated:Connect(trySubmit)

	yesBtn.Activated:Connect(function()
		local sug = currentSuggestion
		if not sug then return end
		ignoreNextChange = true
		textBox.Text = sug.canonical
		ignoreNextChange = false
		updateCounter(sug.canonical)
		declinedCanonical = nil
		declinedForInputKey = nil
		hideSuggest()
		Sound.play("pop")
		dockPresenter.nudge(0.9)
		textBox:CaptureFocus()
		textBox.CursorPosition = #textBox.Text + 1
	end)

	noBtn.Activated:Connect(function()
		if currentSuggestion then
			declinedCanonical = currentSuggestion.canonical
			declinedForInputKey = AnswerMatcher.key(textBox.Text)
		end
		hideSuggest()
		Sound.play("dismiss")
	end)

	textBox:GetPropertyChangedSignal("Text"):Connect(function()
		local text = textBox.Text
		updateCounter(text)
		if ignoreNextChange then
			ignoreNextChange = false
			return
		end
		if not active or submitted then return end

		Sound.play("key")

		local currentKey = AnswerMatcher.key(text)
		if declinedForInputKey and currentKey ~= declinedForInputKey then
			declinedCanonical = nil
			declinedForInputKey = nil
		end

		requestSeq += 1
		local mySeq = requestSeq

		local trimmed = trim(text)
		local len = utf8.len(trimmed) or 0
		if len < 2 or len > Config.MAX_ANSWER_LENGTH then
			hideSuggest()
			return
		end

		task.delay(Config.SUGGEST_DEBOUNCE, function()
			if mySeq ~= requestSeq or not active or submitted then return end
			local sug = ctx.suggest(trimmed)
			if mySeq ~= requestSeq or not active or submitted then return end
			if sug and type(sug.canonical) == "string" then
				local keyNow = AnswerMatcher.key(textBox.Text)
				if declinedCanonical == sug.canonical and declinedForInputKey == keyNow then
					hideSuggest()
					return
				end
				showSuggest(sug)
			else
				hideSuggest()
			end
		end)
	end)

	-- ── Публичное API ────────────────────────────────────────────────────────
	function self.show(state, alreadySubmittedDisplay: string?)
		active = true
		submitted = false
		sending = false
		requestSeq += 1
		declinedCanonical = nil
		declinedForInputKey = nil
		hideSuggest()

		promptLabel.Text = state.prompt or ""
		timerFill.Size = UDim2.fromScale(1, 1)
		timerFill.BackgroundColor3 = C.Ink

		if type(alreadySubmittedDisplay) == "string" and alreadySubmittedDisplay ~= "" then
			setSubmittedUI(alreadySubmittedDisplay)
		else
			ignoreNextChange = true
			textBox.Text = ""
			ignoreNextChange = false
			updateCounter("")
			inputRow.Visible = true
			submittedRow.Visible = false
		end

		dockPresenter.show()
		if not submitted then
			task.delay(0.12, function()
				if active and not submitted then
					textBox:CaptureFocus()
				end
			end)
		end
	end

	function self.setProgress(doneCount: number, totalCount: number)
		progressLabel.Text = string.format("Ответили: %d / %d", doneCount or 0, math.max(totalCount or 1, 1))
	end

	function self.setTimer(remaining: number, total: number)
		local denom = math.max(total or Config.ROUND_SECONDS, 1)
		local alpha = math.clamp(remaining / denom, 0, 1)
		timerFill.Size = UDim2.fromScale(alpha, 1)
		timerFill.BackgroundColor3 = (remaining <= 5 and remaining > 0) and C.Danger or C.Ink
	end

	function self.onSubmitResult(res)
		sending = false
		if res and res.ok then
			setSubmittedUI(res.display or textBox.Text)
			Sound.submit()
			dockPresenter.nudge(1.1)
		else
			shakeError(res and res.reason or "Не удалось отправить ответ")
		end
	end

	function self.hide()
		active = false
		requestSeq += 1
		hideSuggest()
		textBox:ReleaseFocus()
		dockPresenter.hide()
	end

	return self
end

return AnswerView
