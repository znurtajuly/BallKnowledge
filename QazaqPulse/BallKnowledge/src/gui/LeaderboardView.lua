-- LeaderboardView · таблица лидеров между раундами и финальный подиум матча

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

local LeaderboardView = {}

local MEDAL_COLORS = {
	[1] = Color3.fromHex("EAB308"),
	[2] = Color3.fromHex("94A3B8"),
	[3] = Color3.fromHex("D97706"),
}

function LeaderboardView.new(root: Frame)
	local self = {}

	local card = Components.card("light", {
		Name = "LeaderboardCard",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.52, 0),
		Size = UDim2.new(0.92, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ZIndex = 10,
		Parent = root,
	})
	Create("UISizeConstraint", { MaxSize = Vector2.new(580, 560), Parent = card })
	Components.padding(card, 24, 22)
	Components.list(card, Enum.FillDirection.Vertical, 14)

	-- Шапка
	local header = Create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 46),
		LayoutOrder = 1,
		Parent = card,
	})
	local titleLabel = Components.label({
		Text = "Таблица лидеров",
		FontFace = Theme.Font.ExtraBold,
		TextSize = 24,
		TextColor3 = C.Ink,
		Size = UDim2.new(1, 0, 0, 28),
		Parent = header,
	})
	local subLabel = Components.label({
		Text = "",
		FontFace = Theme.Font.Medium,
		TextSize = 13,
		TextColor3 = C.Muted,
		Position = UDim2.fromOffset(0, 28),
		Size = UDim2.new(1, 0, 0, 18),
		Parent = header,
	})

	-- Финальный подиум победителя (только при state.final == true)
	local winnerBanner = Components.card("dark", {
		Name = "WinnerBanner",
		Size = UDim2.new(1, 0, 0, 76),
		Radius = Theme.Radius.Inner,
		Visible = false,
		LayoutOrder = 2,
		Parent = card,
	})
	Components.padding(winnerBanner, 16, 12)
	local winnerStroke = winnerBanner:FindFirstChildOfClass("UIStroke")
	if winnerStroke then
		winnerStroke.Color = C.Gold
		winnerStroke.Transparency = 0.25
		winnerStroke.Thickness = 2
	end
	local winnerAvatarSlot = Create("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(50, 50),
		BackgroundTransparency = 1,
		Parent = winnerBanner,
	})
	Components.label({
		Text = "ПОБЕДИТЕЛЬ МАТЧА",
		FontFace = Theme.Font.ExtraBold,
		TextSize = 10,
		TextColor3 = C.Gold,
		Position = UDim2.fromOffset(64, 4),
		Size = UDim2.new(1, -150, 0, 14),
		Parent = winnerBanner,
	})
	local winnerName = Components.label({
		Text = "",
		FontFace = Theme.Font.ExtraBold,
		TextSize = 20,
		TextColor3 = C.Snow,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(64, 20),
		Size = UDim2.new(1, -150, 0, 28),
		Parent = winnerBanner,
	})
	local winnerPoints = Components.label({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(82, 32),
		Text = "",
		FontFace = Theme.Font.ExtraBold,
		TextSize = 22,
		TextColor3 = C.Gold,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = winnerBanner,
	})

	-- Список игроков
	local rowsScroll = Create("ScrollingFrame", {
		Name = "RowsScroll",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = C.Ink,
		ScrollBarImageTransparency = 0.7,
		LayoutOrder = 3,
		Parent = card,
	})
	Create("UISizeConstraint", { MaxSize = Vector2.new(600, 320), Parent = rowsScroll })
	Components.list(rowsScroll, Enum.FillDirection.Vertical, 8)

	local presenter = Components.presenter(card, {
		offset = Vector2.new(0, 20),
		scaleFrom = 0.94,
		static = true,
	})

	local rowSprings: { any } = {}
	local hideToken = 0

	local function clearDynamic()
		for _, s in ipairs(rowSprings) do
			s:destroy()
		end
		table.clear(rowSprings)
		for _, c in ipairs(winnerAvatarSlot:GetChildren()) do
			c:Destroy()
		end
		for _, c in ipairs(rowsScroll:GetChildren()) do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
	end

	function self.show(state, localUserId: number)
		hideToken += 1
		clearDynamic()

		local isFinal = state.final == true
		local standings = state.standings or {}

		titleLabel.Text = isFinal and "Итоги матча" or "Таблица лидеров"
		if isFinal then
			subLabel.Text = string.format("Матч завершён (%d раундов)", state.totalRounds or 1)
		else
			subLabel.Text = string.format("После раунда %d из %d", state.round or 1, state.totalRounds or 1)
		end

		if isFinal and #standings > 0 then
			local top = standings[1]
			winnerBanner.Visible = true
			winnerName.Text = top.name or "Игрок"
			winnerPoints.Text = tostring(top.total or 0)
			Components.avatar(top.userId or 0, 50, { Parent = winnerAvatarSlot })
		else
			winnerBanner.Visible = false
		end

		for rank, entry in ipairs(standings) do
			local isSelf = entry.userId == localUserId
			local rowWrap = Create("Frame", {
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, 52),
				LayoutOrder = rank,
				Parent = rowsScroll,
			})

			local row = Create("Frame", {
				Position = UDim2.fromOffset(0, 10),
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = isSelf and C.Ink or C.White,
				BackgroundTransparency = isSelf and 0.92 or 0.35,
				BorderSizePixel = 0,
				Parent = rowWrap,
			})
			Components.corner(row, Theme.Radius.Inner)
			Components.stroke(row, C.Ink, isSelf and 0.65 or 0.9)
			Components.padding(row, 12, 0)

			local medalColor = MEDAL_COLORS[rank]
			local badge = Create("Frame", {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromScale(0, 0.5),
				Size = UDim2.fromOffset(28, 28),
				BackgroundColor3 = medalColor or C.Ink,
				BackgroundTransparency = medalColor and 0 or 0.88,
				BorderSizePixel = 0,
				Parent = row,
			})
			Components.corner(badge, Theme.Radius.Pill)
			Components.label({
				Text = tostring(rank),
				FontFace = Theme.Font.ExtraBold,
				TextSize = 13,
				TextColor3 = medalColor and C.White or C.Ink,
				TextXAlignment = Enum.TextXAlignment.Center,
				Size = UDim2.fromScale(1, 1),
				Parent = badge,
			})

			Components.avatar(entry.userId or 0, 34, {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 38, 0.5, 0),
				Parent = row,
			})

			Components.label({
				Text = (entry.name or "Игрок") .. (isSelf and " (вы)" or ""),
				FontFace = isSelf and Theme.Font.ExtraBold or Theme.Font.Bold,
				TextSize = 15,
				TextColor3 = C.Ink,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Position = UDim2.fromOffset(82, 0),
				Size = UDim2.new(1, -200, 1, 0),
				Parent = row,
			})

			local delta = entry.delta or 0
			local deltaColor = C.Muted
			if delta > 0 and (entry.tier or 0) > 0 then
				deltaColor = Tiers.get(entry.tier).color
			end
			Components.label({
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -68, 0.5, 0),
				Size = UDim2.fromOffset(62, 24),
				Text = delta > 0 and ("+" .. tostring(delta)) or "0",
				FontFace = Theme.Font.Bold,
				TextSize = 13,
				TextColor3 = deltaColor,
				TextXAlignment = Enum.TextXAlignment.Right,
				Parent = row,
			})

			Components.label({
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.fromScale(1, 0.5),
				Size = UDim2.fromOffset(60, 24),
				Text = tostring(entry.total or 0),
				FontFace = Theme.Font.ExtraBold,
				TextSize = 17,
				TextColor3 = C.Ink,
				TextXAlignment = Enum.TextXAlignment.Right,
				Parent = row,
			})

			local s = Spring.new(12, Theme.Spring.Gentle, function(y)
				if row.Parent then
					row.Position = UDim2.fromOffset(0, y)
				end
			end)
			table.insert(rowSprings, s)
			task.delay((rank - 1) * 0.045, function()
				s:to(0)
			end)
		end

		presenter.show()
		if isFinal then
			Sound.winner()
		else
			Sound.board()
		end
	end

	function self.hide()
		hideToken += 1
		local myHide = hideToken
		presenter.hide()
		task.delay(0.45, function()
			if myHide == hideToken then
				clearDynamic()
			end
		end)
	end

	return self
end

return LeaderboardView
