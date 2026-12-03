-- BallKnowledgeClient · главный клиентский контроллер интерфейса
-- Не трогает 3D-сцену и камеру — только ScreenGui и клиентские SpeechBubbles.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local localPlayer = Players.LocalPlayer
local screenGui = script.Parent

local Shared = ReplicatedStorage:WaitForChild("BallKnowledge")
local Config = require(Shared:WaitForChild("Config"))
local UI = Shared:WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme"))
local Create = require(UI:WaitForChild("Create"))
local Sound = require(UI:WaitForChild("Sound"))

local Remotes = Shared:WaitForChild("Remotes")
local StateEvent = Remotes:WaitForChild("State") :: RemoteEvent
local ProgressEvent = Remotes:WaitForChild("Progress") :: RemoteEvent
local SubmitEvent = Remotes:WaitForChild("Submit") :: RemoteEvent
local SubmitResultEvent = Remotes:WaitForChild("SubmitResult") :: RemoteEvent
local SuggestFunction = Remotes:WaitForChild("Suggest") :: RemoteFunction
local SyncFunction = Remotes:WaitForChild("Sync") :: RemoteFunction

local Hud = require(script.Parent:WaitForChild("Hud"))
local IntroView = require(script.Parent:WaitForChild("IntroView"))
local AnswerView = require(script.Parent:WaitForChild("AnswerView"))
local RevealView = require(script.Parent:WaitForChild("RevealView"))
local LeaderboardView = require(script.Parent:WaitForChild("LeaderboardView"))
local SpeechBubbles = require(script.Parent:WaitForChild("SpeechBubbles"))

-- Инициализация звука
Sound.init()

-- Корневой контейнер на весь экран
local root = Create("Frame", {
	Name = "Root",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Parent = screenGui,
})

local hud = Hud.new(root)
local speechBubbles = SpeechBubbles.new(screenGui)
local introView = IntroView.new(root)
local revealView = RevealView.new(root)
local leaderboardView = LeaderboardView.new(root)

local answerView = AnswerView.new(root, {
	toast = function(msg: string)
		hud.toast(msg)
	end,
	submit = function(text: string, declined: string?)
		SubmitEvent:FireServer(text, declined)
	end,
	suggest = function(text: string)
		local ok, res = pcall(function()
			return SuggestFunction:InvokeServer(text)
		end)
		if ok then
			return res
		end
		return nil
	end,
})

-- ─────────────────────────────────────────────────────────────────────────────
-- Переключение фаз
-- ─────────────────────────────────────────────────────────────────────────────

local currentPhase = "Waiting"
local currentEndsAt = 0
local currentRoundSeconds = Config.ROUND_SECONDS
local lastTickSecond = -1
local playedTimeUp = false

local function applyState(state, alreadySubmitted: string?)
	if type(state) ~= "table" then return end

	local phase = state.phase or "Waiting"
	currentPhase = phase
	currentEndsAt = state.endsAt or 0
	currentRoundSeconds = state.roundSeconds or Config.ROUND_SECONDS
	lastTickSecond = -1
	playedTimeUp = false

	-- Скрываем экраны других фаз
	if phase ~= "Intro" then introView.hide() end
	if phase ~= "Answering" then answerView.hide() end
	if phase ~= "Reveal" then
		revealView.hide()
		speechBubbles.clear()
	end
	if phase ~= "Leaderboard" then leaderboardView.hide() end

	if phase == "Waiting" then
		hud.dim(1)
		hud.hideTop()
		hud.status("Ожидание игроков...")
	elseif phase == "Intermission" then
		hud.dim(1)
		hud.hideTop()
		local rem = math.max(0, math.ceil(currentEndsAt - workspace:GetServerTimeNow()))
		hud.status(string.format("Новый матч через %d с", rem))
	elseif phase == "Intro" then
		hud.dim(Theme.Alpha.Dim)
		hud.showTop(state)
		hud.setTimerVisible(false)
		hud.hideStatus()
		introView.show(state)
		Sound.intro()
	elseif phase == "Answering" then
		hud.dim(Theme.Alpha.DimLight)
		hud.showTop(state)
		hud.setTimerVisible(true)
		hud.hideStatus()
		answerView.show(state, alreadySubmitted)
		answerView.setProgress(0, math.max(#Players:GetPlayers(), 1))
	elseif phase == "Reveal" then
		hud.dim(Theme.Alpha.Dim)
		hud.showTop(state)
		hud.setTimerVisible(false)
		hud.hideStatus()
		revealView.show(state, localPlayer.UserId, speechBubbles)
	elseif phase == "Leaderboard" then
		hud.dim(Theme.Alpha.Dim)
		hud.showTop(state)
		hud.setTimerVisible(false)
		hud.hideStatus()
		leaderboardView.show(state, localPlayer.UserId)
	end
end

StateEvent.OnClientEvent:Connect(function(state)
	applyState(state, nil)
end)

ProgressEvent.OnClientEvent:Connect(function(p)
	if type(p) ~= "table" or currentPhase ~= "Answering" then return end
	answerView.setProgress(p.submitted or 0, p.total or 1)
	if type(p.endsAt) == "number" then
		currentEndsAt = p.endsAt
	end
end)

SubmitResultEvent.OnClientEvent:Connect(function(res)
	answerView.onSubmitResult(res)
end)

-- ─────────────────────────────────────────────────────────────────────────────
-- Таймеры и звуковые тики
-- ─────────────────────────────────────────────────────────────────────────────

RunService.RenderStepped:Connect(function()
	if currentEndsAt <= 0 then return end
	local rem = currentEndsAt - workspace:GetServerTimeNow()

	if currentPhase == "Intermission" then
		local sec = math.max(0, math.ceil(rem))
		if sec ~= lastTickSecond then
			lastTickSecond = sec
			hud.status(sec > 0 and string.format("Новый матч через %d с", sec) or "Запуск матча...")
		end
	elseif currentPhase == "Intro" then
		introView.setProgress(math.clamp(rem / Config.INTRO_SECONDS, 0, 1))
	elseif currentPhase == "Answering" then
		local clamped = math.max(0, rem)
		hud.setTimer(clamped)
		answerView.setTimer(clamped, currentRoundSeconds)

		local sec = math.ceil(clamped)
		if sec ~= lastTickSecond then
			lastTickSecond = sec
			if sec <= 5 and sec >= 1 then
				Sound.play("tickUrgent")
			elseif sec <= 10 and sec >= 6 then
				Sound.play("tick")
			elseif sec <= 0 and not playedTimeUp then
				playedTimeUp = true
				Sound.play("timeUp")
			end
		end
	end
end)

-- Синхронизация при входе в уже идущий матч
task.spawn(function()
	local ok, state, alreadySubmitted = pcall(function()
		return SyncFunction:InvokeServer()
	end)
	if ok and state then
		applyState(state, alreadySubmitted)
	end
end)
