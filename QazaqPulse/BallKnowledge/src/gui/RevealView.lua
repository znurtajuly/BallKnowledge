-- RevealView · поочерёдное вскрытие ответов игроков (от меньших очков к большим)

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("BallKnowledge")
local Tiers = require(Shared:WaitForChild("Tiers"))
local UI = Shared:WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme"))
local Spring = require(UI:WaitForChild("Spring"))
local Create = require(UI:WaitForChild("Create"))
local Components = require(UI:WaitForChild("Components"))
local Sound = require(UI:WaitForChild("Sound"))

local C = Theme.Color

local RevealView = {}

local function tierAccent(res): (Color3, string, boolean)
	if res.noAnswer or (res.tier or 0) <= 0 then
		return C.Muted, Tiers.NO_ANSWER_LABEL, false
	end
	if res.flag == "miss" or res.flag == "junk" then
		return Tiers.get(1).color, Tiers.MISS_LABEL, false
	end
	local t = Tiers.get(res.tier)
	return t.color, t.name, (res.tier == 8)
end

local function spawnCookedSparks(parent: GuiObject)
	local t8 = Tiers.get(8)
	local rng = Random.new()
	for i = 1, 7 do
		local dotSize = rng:NextInteger(4, 6)
		local startX = rng:NextNumber(0.65, 0.94)
		local startY = rng:NextNumber(0.25, 0.75)
		local dot = Create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(startX, startY),
			Size = UDim2.fromOffset(dotSize, dotSize),
			BackgroundColor3 = (i % 2 == 0) and t8.color or (t8.color2 :: Color3),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			ZIndex = 6,
			Parent = parent,
		})
		Components.corner(dot, Theme.Radius.Pill)

		local dx = rng:NextNumber(-42, 42)
		local dy = rng:NextNumber(-26, 26)
		local posSpring = Spring.new(Vector2.zero, { response = 0.75, damping = 0.85 }, function(v)
			if dot.Parent then
				dot.Position = UDim2.new(startX, v.X, startY, v.Y)
			end
		end)
		local fadeSpring = Spring.new(0, { response = 0.8, damping = 1 }, function(a)
			if dot.Parent then
				dot.BackgroundTransparency = math.clamp(a, 0, 1)
			end
		end)
		posSpring:to(Vector2.new(dx, dy))
		fadeSpring:to(1)
		task.delay(0.95, function()
			posSpring:destroy()
			fadeSpring:destroy()
			if dot.Parent then
				dot:Destroy()
			end
		end)
	end
end

function RevealView.new(root: Frame)
	local self = {}

	local panel = Create("Frame", {
		Name = "RevealPanel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.53, 0),
		Size = UDim2.new(0.92, 0, 0.74, 0),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 10,
		Parent = root,
	})
	Create("UISizeConstraint", { MaxSize = Vector2.new(660, 560), Parent = panel })
	Components.list(panel, Enum.FillDirection.Vertical, 10, {
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	})

	-- Шапка
	local headerCard = Components.card("dark", {
		Name = "RevealHeader",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Radius = Theme.Radius.Inner,
		LayoutOrder = 1,
		Parent = panel,
	})
	Components.padding(headerCard, 18, 12)
	Components.list(headerCard, Enum.FillDirection.Vertical, 2)
	Components.label({
		Text = "РЕЗУЛЬТАТЫ РАУНДА",
		FontFace = Theme.Font.ExtraBold,
		TextSize = 11,
		TextColor3 = C.MutedDark,
		Size = UDim2.new(1, 0, 0, 16),
		LayoutOrder = 1,
		Parent = headerCard,
	})
	local headerPrompt = Components.label({
		Text = "",
		FontFace = Theme.Font.Bold,
		TextSize = 18,
		TextColor3 = C.Snow,
		TextWrapped = true,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		LayoutOrder = 2,
		Parent = headerCard,
	})
	local headerPresenter = Components.presenter(headerCard, { offset = Vector2.new(0, -14), scaleFrom = 0.96 })

	-- Список карточек ответов
	local scroll = Create("ScrollingFrame", {
		Name = "ResultsScroll",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 1, -150),
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = C.White,
		ScrollBarImageTransparency = 0.65,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		LayoutOrder = 2,
		Parent = panel,
	})
	Create("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), Parent = scroll })
	Components.list(scroll, Enum.FillDirection.Vertical, 8)

	-- Подсказка «Можно было назвать» (тиры 7–8)
	local rareCard = Components.card("dark", {
		Name = "RareExamples",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Radius = Theme.Radius.Inner,
		LayoutOrder = 3,
		Parent = panel,
	})
	Components.padding(rareCard, 16, 10)
	Components.list(rareCard, Enum.FillDirection.Vertical, 6)
	Components.label({
		Text = "МОЖНО БЫЛО НАЗВАТЬ",
		FontFace = Theme.Font.ExtraBold,
		TextSize = 11,
		TextColor3 = C.MutedDark,
		Size = UDim2.new(1, 0, 0, 16),
		LayoutOrder = 1,
		Parent = rareCard,
	})
	local rareRow = Create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2,
		Parent = rareCard,
	})
	Components.list(rareRow, Enum.FillDirection.Horizontal, 8, {
		Wraps = true,
		VerticalAlignment = Enum.VerticalAlignment.Center,
	})
	local rarePresenter = Components.presenter(rareCard, { offset = Vector2.new(0, 14), scaleFrom = 0.96, static = true })

	-- ── Внутреннее состояние ─────────────────────────────────────────────────
	local runToken = 0
	local hideToken = 0
	local activeRows: { { frame: Frame, presenter: any } } = {}
	local activeCounters: { RBXScriptConnection } = {}

	local function clearDynamic()
		for _, conn in ipairs(activeCounters) do
			conn:Disconnect()
		end
		table.clear(activeCounters)
		for _, item in ipairs(activeRows) do
			item.frame:Destroy()
		end
		table.clear(activeRows)
		for _, child in ipairs(rareRow:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
	end

	local function animatePoints(label: TextLabel, targetPoints: number, instant: boolean, myRun: number)
		if instant or targetPoints <= 0 then
			label.Text = targetPoints > 0 and ("+" .. tostring(targetPoints)) or "0"
			return
		end
		local started = os.clock()
		local duration = 0.55
		local conn: RBXScriptConnection
		conn = RunService.RenderStepped:Connect(function()
			if myRun ~= runToken or not label.Parent then
				conn:Disconnect()
				return
			end
			local t = math.clamp((os.clock() - started) / duration, 0, 1)
			local eased = 1 - (1 - t) ^ 3
			local val = math.floor(targetPoints * eased + 0.5)
			label.Text = "+" .. tostring(val)
			if t < 1 then
				Sound.play("countTick")
			else
				label.Text = "+" .. tostring(targetPoints)
				conn:Disconnect()
			end
		end)
		table.insert(activeCounters, conn)
	end

	local function buildCard(res, order: number, localUserId: number)
		local accentColor, _, isCooked = tierAccent(res)
		local isSigma = res.tier == 7 and not res.flag
		local isSelf = res.userId == localUserId

		local row = Components.card("light", {
			Name = "Result_" .. tostring(order),
			Size = UDim2.new(1, 0, 0, 72),
			LayoutOrder = order,
			ClipsDescendants = false,
			Parent = scroll,
		})

		local stroke = row:FindFirstChildOfClass("UIStroke")
		if stroke then
			if isCooked then
				stroke.Thickness = 2
				stroke.Color = C.White
				stroke.Transparency = 0.1
				Components.cookedGradient(stroke, true)
			elseif isSigma then
				stroke.Thickness = 2
				stroke.Color = accentColor
				stroke.Transparency = 0.25
			elseif isSelf then
				stroke.Color = C.Ink
				stroke.Transparency = 0.55
			end
		end

		-- Цветная полоса тира слева
		local bar = Create("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 10, 0.5, 0),
			Size = UDim2.fromOffset(4, 46),
			BackgroundColor3 = isCooked and C.White or accentColor,
			BorderSizePixel = 0,
			Parent = row,
		})
		Components.corner(bar, Theme.Radius.Pill)
		if isCooked then
			Components.cookedGradient(bar, true)
		end

		Components.avatar(res.userId or 0, 42, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 22, 0.5, 0),
			Parent = row,
		})

		-- Центральный блок: имя + ответ
		local info = Create("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(74, 10),
			Size = UDim2.new(1, -236, 1, -20),
			Parent = row,
		})

		local nameRow = Create("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 18),
			Parent = info,
		})
		Components.list(nameRow, Enum.FillDirection.Horizontal, 6, {
			VerticalAlignment = Enum.VerticalAlignment.Center,
		})
		Components.label({
			Text = res.name or "Игрок",
			FontFace = Theme.Font.SemiBold,
			TextSize = 13,
			TextColor3 = C.Muted,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromScale(0, 1),
			LayoutOrder = 1,
			Parent = nameRow,
		})
		if isSelf then
			local youTag = Create("Frame", {
				BackgroundColor3 = C.Ink,
				BackgroundTransparency = 0.1,
				BorderSizePixel = 0,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, 16),
				LayoutOrder = 2,
				Parent = nameRow,
			})
			Components.corner(youTag, Theme.Radius.Pill)
			Components.padding(youTag, 6, 0)
			Components.label({
				Text = "ВЫ",
				FontFace = Theme.Font.ExtraBold,
				TextSize = 9,
				TextColor3 = C.Snow,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromScale(0, 1),
				Parent = youTag,
			})
		end
		if res.corrected and not res.noAnswer then
			Components.label({
				Text = "· исправлено",
				FontFace = Theme.Font.Medium,
				TextSize = 11,
				TextColor3 = C.Muted,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromScale(0, 1),
				LayoutOrder = 3,
				Parent = nameRow,
			})
		end

		Components.label({
			Text = res.noAnswer and "Не успел ответить" or (res.answer or "—"),
			FontFace = Theme.Font.ExtraBold,
			TextSize = 18,
			TextColor3 = res.noAnswer and C.Muted or C.Ink,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(0, 22),
			Size = UDim2.new(1, 0, 0, 26),
			Parent = info,
		})

		-- Правый блок: плашка тира + очки
		local right = Create("Frame", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -14, 0.5, 0),
			Size = UDim2.fromOffset(146, 52),
			BackgroundTransparency = 1,
			Parent = row,
		})
		Components.list(right, Enum.FillDirection.Vertical, 4, {
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		})

		local pill = Components.tierPill(res.tier or 0, res.flag, { LayoutOrder = 1 })
		pill.Parent = right

		local ptsLabel = Components.label({
			Text = "0",
			FontFace = Theme.Font.ExtraBold,
			TextSize = 17,
			TextColor3 = (res.points or 0) > 0 and C.Ink or C.Muted,
			TextXAlignment = Enum.TextXAlignment.Right,
			Size = UDim2.new(1, 0, 0, 20),
			LayoutOrder = 2,
			Parent = right,
		})

		local presenter = Components.presenter(row, {
			offset = Vector2.new(0, 16),
			scaleFrom = 0.92,
			spring = Theme.Spring.Bouncy,
		})

		return row, presenter, ptsLabel, isCooked, isSigma
	end

	local function buildRareChips(rareList)
		for i, item in ipairs(rareList) do
			local chip = Create("Frame", {
				BackgroundColor3 = C.White,
				BackgroundTransparency = 0.9,
				BorderSizePixel = 0,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, 26),
				LayoutOrder = i,
				Parent = rareRow,
			})
			Components.corner(chip, Theme.Radius.Pill)
			Components.padding(chip, 10, 0)
			Components.list(chip, Enum.FillDirection.Horizontal, 6, {
				VerticalAlignment = Enum.VerticalAlignment.Center,
			})

			local t = Tiers.get(item.tier or 7)
			local dot = Create("Frame", {
				Size = UDim2.fromOffset(7, 7),
				BackgroundColor3 = t.color,
				BorderSizePixel = 0,
				LayoutOrder = 1,
				Parent = chip,
			})
			Components.corner(dot, Theme.Radius.Pill)

			Components.label({
				Text = item.name or "",
				FontFace = Theme.Font.Bold,
				TextSize = 12,
				TextColor3 = C.Snow,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromScale(0, 1),
				LayoutOrder = 2,
				Parent = chip,
			})
		end
	end

	function self.show(state, localUserId: number, speechBubbles)
		runToken += 1
		hideToken += 1
		local myRun = runToken
		clearDynamic()

		panel.Visible = true
		headerPrompt.Text = state.prompt or ""
		scroll.CanvasPosition = Vector2.zero
		rarePresenter.hide(true)
		headerPresenter.show()

		local results = state.results or {}
		local rareList = state.rare or {}
		local hasRare = #rareList > 0
		if hasRare then
			buildRareChips(rareList)
			scroll.Size = UDim2.new(1, 0, 1, -156)
		else
			scroll.Size = UDim2.new(1, 0, 1, -86)
		end

		local stepSec = state.stepSeconds or 1.35
		-- Если игрок подключился посреди фазы Reveal — показываем уже прошедшие карточки сразу
		local totalDuration = math.max(6, #results * stepSec + 4.5)
		local remaining = (state.endsAt or 0) - workspace:GetServerTimeNow()
		local elapsed = math.max(0, totalDuration - remaining)
		local catchUpCount = math.clamp(math.floor(elapsed / stepSec), 0, #results)

		local built = {}
		for i, res in ipairs(results) do
			local row, presenter, ptsLabel, isCooked, isSigma = buildCard(res, i, localUserId)
			table.insert(activeRows, { frame = row, presenter = presenter })
			table.insert(built, {
				res = res,
				row = row,
				presenter = presenter,
				ptsLabel = ptsLabel,
				isCooked = isCooked,
				isSigma = isSigma,
			})
		end

		local function revealOne(entry, instant: boolean)
			entry.presenter.show(instant)
			animatePoints(entry.ptsLabel, entry.res.points or 0, instant, myRun)
			if not instant then
				if entry.isCooked then
					entry.presenter.nudge(1.8)
					spawnCookedSparks(entry.row)
				elseif entry.isSigma then
					entry.presenter.nudge(1.2)
				end
				Sound.tier(entry.res.flag and 1 or (entry.res.tier or 0))
			end
			if speechBubbles then
				speechBubbles.show(entry.res)
			end
			-- Автопрокрутка к новой карточке
			task.defer(function()
				if myRun == runToken and scroll.Parent then
					local maxY = math.max(0, scroll.AbsoluteCanvasSize.Y - scroll.AbsoluteWindowSize.Y)
					scroll.CanvasPosition = Vector2.new(0, maxY)
				end
			end)
		end

		task.spawn(function()
			for i = 1, catchUpCount do
				if myRun ~= runToken then return end
				revealOne(built[i], true)
			end
			if catchUpCount == 0 and #built > 0 then
				task.wait(0.28)
			end
			for i = catchUpCount + 1, #built do
				if myRun ~= runToken then return end
				revealOne(built[i], false)
				if i < #built then
					task.wait(stepSec)
				end
			end
			if myRun ~= runToken then return end
			if hasRare then
				task.wait(0.45)
				if myRun ~= runToken then return end
				rarePresenter.show()
				Sound.play("pop")
			end
		end)
	end

	function self.hide()
		runToken += 1
		hideToken += 1
		local myHide = hideToken
		headerPresenter.hide()
		rarePresenter.hide()
		for _, item in ipairs(activeRows) do
			item.presenter.hide()
		end
		task.delay(0.45, function()
			if myHide == hideToken then
				clearDynamic()
				panel.Visible = false
			end
		end)
	end

	return self
end

return RevealView
