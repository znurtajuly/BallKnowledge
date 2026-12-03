-- Hud · затемнение сцены, верхняя плашка раунда/таймера, нижний статус, тосты

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UI = ReplicatedStorage:WaitForChild("BallKnowledge"):WaitForChild("UI")

local Theme = require(UI:WaitForChild("Theme"))
local Spring = require(UI:WaitForChild("Spring"))
local Create = require(UI:WaitForChild("Create"))
local Components = require(UI:WaitForChild("Components"))
local Sound = require(UI:WaitForChild("Sound"))

local C = Theme.Color

local Hud = {}

function Hud.new(root: Frame, ctx)
	local self = {}

	-- Затемнение сцены ------------------------------------------------------
	local dim = Create("Frame", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.Ink,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 0,
		Parent = root,
	})
	local dimSpring = Spring.new(1, Theme.Spring.Smooth, function(v)
		dim.BackgroundTransparency = v
		dim.Visible = v < 0.995
	end)
	function self.dim(transparency: number?)
		dimSpring:to(transparency or 1)
	end

	-- Верхняя плашка: РАУНД · КАТЕГОРИЯ · ТАЙМЕР -------------------------------
	local top = Components.card("dark", {
		Name = "TopPill",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 18),
		Size = UDim2.fromOffset(0, 44),
		AutomaticSize = Enum.AutomaticSize.X,
		Radius = Theme.Radius.Pill,
		ZIndex = 5,
		Parent = root,
	})
	Create("UIPadding", { PaddingLeft = UDim.new(0, 20), PaddingRight = UDim.new(0, 8), Parent = top })
	Components.list(top, Enum.FillDirection.Horizontal, 12, { VerticalAlignment = Enum.VerticalAlignment.Center })

	local roundLabel = Components.label({
		Text = "РАУНД 1 / 6",
		FontFace = Theme.Font.ExtraBold,
		TextSize = 13,
		TextColor3 = C.Snow,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		LayoutOrder = 1,
		Parent = top,
	})
	local function sep(order: number)
		local d = Create("Frame", {
			Size = UDim2.fromOffset(4, 4),
			BackgroundColor3 = C.MutedDark,
			BackgroundTransparency = 0.3,
			BorderSizePixel = 0,
			LayoutOrder = order,
			Parent = top,
		})
		Components.corner(d, Theme.Radius.Pill)
		return d
	end
	sep(2)
	local categoryLabel = Components.label({
		Text = "",
		FontFace = Theme.Font.SemiBold,
		TextSize = 14,
		TextColor3 = C.MutedDark,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		LayoutOrder = 3,
		Parent = top,
	})
	local timerSep = sep(4)

	-- таймер в отдельной «капсуле» справа
	local timerBox = Create("Frame", {
		Size = UDim2.fromOffset(52, 32),
		BackgroundColor3 = C.White,
		BackgroundTransparency = 0.9,
		BorderSizePixel = 0,
		LayoutOrder = 5,
		Parent = top,
	})
	Components.corner(timerBox, Theme.Radius.Pill)
	local timerLabel = Components.label({
		Text = "25",
		FontFace = Theme.Font.ExtraBold,
		TextSize = 18,
		TextColor3 = C.Snow,
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = timerBox,
	})
	local timerScale = Create("UIScale", { Parent = timerBox })
	local timerSpring = Spring.new(1, Theme.Spring.Bouncy, function(v)
		timerScale.Scale = v
	end)

	local topPresenter = Components.presenter(top, { offset = Vector2.new(0, -14), scaleFrom = 0.92 })

	local lastShownSecond = -1
	function self.showTop(state)
		lastShownSecond = -1
		timerLabel.TextColor3 = C.Snow
		roundLabel.Text = string.format("РАУНД %d / %d", state.round or 1, state.totalRounds or 1)
		categoryLabel.Text = string.upper(state.category or "")
		topPresenter.show()
	end
	function self.hideTop()
		topPresenter.hide()
	end
	function self.setTimerVisible(visible: boolean)
		timerBox.Visible = visible
		timerSep.Visible = visible
	end
	function self.setTimer(seconds: number)
		local s = math.ceil(seconds)
		if s == lastShownSecond then return end
		lastShownSecond = s
		timerLabel.Text = tostring(s)
		local urgent = s <= 5 and s > 0
		timerLabel.TextColor3 = urgent and C.Danger or C.Snow
		if urgent then
			timerSpring:snap(1)
			timerSpring:impulse(3.2) -- тактильный «пульс» каждую секунду
		end
	end

	-- Нижний статус ----------------------------------------------------------
	local status = Components.card("dark", {
		Name = "StatusPill",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -32),
		Size = UDim2.fromOffset(0, 44),
		AutomaticSize = Enum.AutomaticSize.X,
		Radius = Theme.Radius.Pill,
		ZIndex = 5,
		Parent = root,
	})
	Components.padding(status, 22, 0)
	local statusLabel = Components.label({
		Text = "",
		FontFace = Theme.Font.SemiBold,
		TextSize = 15,
		TextColor3 = C.Snow,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		Parent = status,
	})
	local statusPresenter = Components.presenter(status, { offset = Vector2.new(0, 14) })
	function self.status(text: string)
		statusLabel.Text = text
		if not statusPresenter.isShown() then
			statusPresenter.show()
		end
	end
	function self.hideStatus()
		statusPresenter.hide()
	end

	-- Тост -------------------------------------------------------------------
	local toast = Components.card("light", {
		Name = "Toast",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 74),
		Size = UDim2.fromOffset(0, 40),
		AutomaticSize = Enum.AutomaticSize.X,
		Radius = Theme.Radius.Pill,
		ZIndex = 20,
		Parent = root,
	})
	Components.padding(toast, 18, 0)
	local toastLabel = Components.label({
		Text = "",
		FontFace = Theme.Font.SemiBold,
		TextSize = 14,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		Parent = toast,
	})
	local toastPresenter = Components.presenter(toast, { offset = Vector2.new(0, -10) })
	local toastToken = 0
	function self.toast(text: string, seconds: number?)
		toastToken += 1
		local my = toastToken
		toastLabel.Text = text
		toastPresenter.show()
		task.delay(seconds or 2.4, function()
			if my == toastToken then
				toastPresenter.hide()
			end
		end)
	end

	-- Кнопка звука (верхний правый угол) ---------------------------------------
	local muteBtn = Create("TextButton", {
		Name = "MuteToggle",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -18, 0, 18),
		Size = UDim2.fromOffset(0, 36),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = C.Ink,
		BackgroundTransparency = Theme.Alpha.Dark,
		Text = Sound.isMuted() and "Без звука" or "Звук",
		FontFace = Theme.Font.SemiBold,
		TextSize = 13,
		TextColor3 = C.Snow,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		ZIndex = 10,
		Parent = root,
	})
	Components.corner(muteBtn, Theme.Radius.Pill)
	Components.stroke(muteBtn, C.White, Theme.Alpha.StrokeDark)
	Components.padding(muteBtn, 14, 0)
	Components.pressable(muteBtn, { silent = true })

	muteBtn.Activated:Connect(function()
		local nextMuted = not Sound.isMuted()
		Sound.setMuted(nextMuted)
		muteBtn.Text = nextMuted and "Без звука" or "Звук"
		muteBtn.TextColor3 = nextMuted and C.MutedDark or C.Snow
		if not nextMuted then
			Sound.play("click")
		end
	end)

	return self
end

return Hud
