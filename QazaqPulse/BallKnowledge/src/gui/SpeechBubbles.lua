-- SpeechBubbles · 3D-плашки ответов над головами персонажей во время Reveal
-- Не меняет сцену в Workspace и камеру: использует только клиентские BillboardGui.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("BallKnowledge")
local Tiers = require(Shared:WaitForChild("Tiers"))
local UI = Shared:WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme"))
local Spring = require(UI:WaitForChild("Spring"))
local Create = require(UI:WaitForChild("Create"))
local Components = require(UI:WaitForChild("Components"))

local C = Theme.Color

local SpeechBubbles = {}

function SpeechBubbles.new(screenGui: Instance)
	local self = {}

	local container = Create("Folder", {
		Name = "SpeechBubbles",
		Parent = screenGui,
	})

	local active: { [number]: { gui: BillboardGui, spring: any } } = {}

	local function removeBubble(userId: number)
		local entry = active[userId]
		if not entry then return end
		active[userId] = nil
		if entry.spring then
			entry.spring:destroy()
		end
		if entry.gui then
			entry.gui:Destroy()
		end
	end

	function self.show(res)
		local userId = res.userId
		if type(userId) ~= "number" then return end
		removeBubble(userId)

		local player = Players:GetPlayerByUserId(userId)
		local character = player and player.Character
		local head = character and character:FindFirstChild("Head")
		if not head or not head:IsA("BasePart") then return end

		local isCooked = res.tier == 8 and not res.flag
		local isMiss = res.flag == "miss" or res.flag == "junk"
		local accentColor = C.Muted
		local tierText = Tiers.NO_ANSWER_LABEL
		if res.noAnswer then
			accentColor = C.Muted
			tierText = Tiers.NO_ANSWER_LABEL
		elseif isMiss then
			accentColor = Tiers.get(1).color
			tierText = Tiers.MISS_LABEL
		else
			local t = Tiers.get(res.tier)
			accentColor = t.color
			tierText = t.name
		end

		local bb = Create("BillboardGui", {
			Name = "Bubble_" .. tostring(userId),
			Adornee = head,
			StudsOffsetWorldSpace = Vector3.new(0, 2.8, 0),
			AlwaysOnTop = true,
			Size = UDim2.fromOffset(224, 68),
			MaxDistance = 95,
			ResetOnSpawn = false,
			Parent = container,
		})

		local card = Components.card("light", {
			Size = UDim2.fromScale(1, 1),
			Radius = Theme.Radius.Inner,
			Parent = bb,
		})
		local scale = Create("UIScale", { Scale = 0.55, Parent = card })
		Components.padding(card, 12, 8)

		local stroke = card:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Thickness = 2
			stroke.Transparency = 0.1
			if isCooked then
				stroke.Color = C.White
				Components.cookedGradient(stroke, true)
			else
				stroke.Color = accentColor
			end
		end

		local answerText = res.noAnswer and "—" or (res.answer or "—")
		Components.label({
			Text = answerText,
			FontFace = Theme.Font.ExtraBold,
			TextSize = 15,
			TextColor3 = res.noAnswer and C.Muted or C.Ink,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Size = UDim2.new(1, 0, 0, 22),
			Position = UDim2.fromOffset(0, 2),
			Parent = card,
		})

		local metaRow = Create("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 20),
			Position = UDim2.new(0, 0, 1, -20),
			Parent = card,
		})
		Components.label({
			Text = string.upper(tierText),
			FontFace = Theme.Font.ExtraBold,
			TextSize = 11,
			TextColor3 = accentColor,
			Size = UDim2.new(0.65, 0, 1, 0),
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = metaRow,
		})
		Components.label({
			Text = res.points and res.points > 0 and ("+" .. tostring(res.points)) or "0",
			FontFace = Theme.Font.ExtraBold,
			TextSize = 12,
			TextColor3 = C.Ink,
			TextXAlignment = Enum.TextXAlignment.Right,
			Size = UDim2.new(0.35, 0, 1, 0),
			Position = UDim2.fromScale(0.65, 0),
			Parent = metaRow,
		})

		local spring = Spring.new(0.55, Theme.Spring.Bouncy, function(v)
			scale.Scale = v
		end)
		spring:to(1)

		active[userId] = { gui = bb, spring = spring }
	end

	function self.clear()
		for userId in pairs(active) do
			removeBubble(userId)
		end
	end

	return self
end

return SpeechBubbles
