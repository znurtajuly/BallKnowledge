-- GameManager · цикл матча Ball Knowledge
-- Waiting → Intermission → [Intro → Answering (25 с) → Reveal → Leaderboard] × N → Final

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("BallKnowledge")
local Config = require(Shared:WaitForChild("Config"))
local Tiers = require(Shared:WaitForChild("Tiers"))
local AnswerMatcher = require(Shared:WaitForChild("AnswerMatcher"))

local ServerModules = ServerStorage:WaitForChild("BallKnowledge")
local Questions = require(ServerModules:WaitForChild("QuestionsModule"))
local RarityService = require(ServerModules:WaitForChild("RarityService"))

-- ─────────────────────────────────────────────────────────────────────────────
-- Remotes
-- ─────────────────────────────────────────────────────────────────────────────

local remotesFolder = Shared:FindFirstChild("Remotes") or Instance.new("Folder")
remotesFolder.Name = "Remotes"

local function remote(className: string, name: string)
	local r = remotesFolder:FindFirstChild(name) or Instance.new(className)
	r.Name = name
	r.Parent = remotesFolder
	return r
end

local StateEvent = remote("RemoteEvent", "State") :: RemoteEvent -- S→C: смена фазы
local ProgressEvent = remote("RemoteEvent", "Progress") :: RemoteEvent -- S→C: сколько ответили
local SubmitEvent = remote("RemoteEvent", "Submit") :: RemoteEvent -- C→S: ответ
local SubmitResultEvent = remote("RemoteEvent", "SubmitResult") :: RemoteEvent -- S→C: ответ принят
local SuggestFunction = remote("RemoteFunction", "Suggest") :: RemoteFunction -- C→S: «Вы имели в виду?»
local SyncFunction = remote("RemoteFunction", "Sync") :: RemoteFunction -- C→S: текущее состояние
remotesFolder.Parent = Shared

-- ─────────────────────────────────────────────────────────────────────────────
-- Состояние
-- ─────────────────────────────────────────────────────────────────────────────

local function now(): number
	return workspace:GetServerTimeNow()
end

local currentState: { [string]: any } = { phase = "Waiting" }
local scores: { [number]: number } = {}
local round: any = nil -- активный раунд

local function broadcast(state)
	currentState = state
	StateEvent:FireAllClients(state)
end

SyncFunction.OnServerInvoke = function(player: Player)
	local submitted = nil
	if round and round.submissions[player.UserId] then
		submitted = round.submissions[player.UserId].display
	end
	return currentState, submitted
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Игроки и leaderstats
-- ─────────────────────────────────────────────────────────────────────────────

local function setScore(player: Player, value: number)
	scores[player.UserId] = value
	local ls = player:FindFirstChild("leaderstats")
	local v = ls and ls:FindFirstChild("Очки")
	if v then
		(v :: IntValue).Value = value
	end
end

local function onPlayerAdded(player: Player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local v = Instance.new("IntValue")
	v.Name = "Очки"
	v.Value = 0
	v.Parent = ls
	ls.Parent = player
	scores[player.UserId] = scores[player.UserId] or 0
	v.Value = scores[player.UserId]
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, p)
end

local suggestBudget: { [number]: { t: number, n: number } } = {}

Players.PlayerRemoving:Connect(function(player)
	suggestBudget[player.UserId] = nil
	-- очки оставляем до конца матча (на случай переподключения)
end)

-- ─────────────────────────────────────────────────────────────────────────────
-- Утилиты
-- ─────────────────────────────────────────────────────────────────────────────

local function trim(s: string): string
	return (string.gsub(string.gsub(s, "^%s+", ""), "%s+$", ""))
end

local function filterForBroadcast(text: string, userId: number): (string, string)
	local ok, result = pcall(function()
		local filtered = TextService:FilterStringAsync(text, userId, Enum.TextFilterContext.PublicChat)
		return filtered:GetNonChatStringForBroadcastAsync()
	end)
	if ok and type(result) == "string" then
		if result ~= text then
			return result, "masked"
		end
		return result, "ok"
	end
	-- сервис фильтра упал: текст другим не показываем, но и не штрафуем
	return string.rep("•", math.clamp(utf8.len(text) or 6, 3, 12)), "error"
end

local function countTable(t): number
	local n = 0
	for _ in pairs(t) do
		n += 1
	end
	return n
end

local function sendProgress()
	if not round then return end
	ProgressEvent:FireAllClients({
		submitted = countTable(round.submissions),
		total = #Players:GetPlayers(),
		endsAt = round.endsAt,
	})
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Подсказки «Вы имели в виду…?»
-- ─────────────────────────────────────────────────────────────────────────────

SuggestFunction.OnServerInvoke = function(player: Player, text: any)
	if not round or currentState.phase ~= "Answering" then return nil end
	if typeof(text) ~= "string" or #text == 0 or #text > 160 then return nil end

	local b = suggestBudget[player.UserId]
	local t = os.clock()
	if not b or t - b.t >= 1 then
		b = { t = t, n = 0 }
		suggestBudget[player.UserId] = b
	end
	b.n += 1
	if b.n > Config.SUGGEST_RATE_PER_SECOND then return nil end

	local m = AnswerMatcher.match(round.index, text)
	if AnswerMatcher.shouldSuggest(m) then
		return { canonical = m.canonical, kind = m.kind }
	end
	return nil
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Приём ответов
-- ─────────────────────────────────────────────────────────────────────────────

SubmitEvent.OnServerEvent:Connect(function(player: Player, text: any, declined: any)
	local r = round
	if not r or currentState.phase ~= "Answering" then return end
	if now() > r.endsAt + Config.LATE_SUBMIT_TOLERANCE then return end
	if typeof(text) ~= "string" then return end
	local uid = player.UserId
	if r.submissions[uid] or r.pending[uid] then return end

	text = trim(text)
	local len = utf8.len(text)
	if not len or len == 0 then
		SubmitResultEvent:FireClient(player, { ok = false, reason = "Пустой ответ" })
		return
	end
	if len > Config.MAX_ANSWER_LENGTH then
		SubmitResultEvent:FireClient(player, { ok = false, reason = "Слишком длинный ответ" })
		return
	end
	if typeof(declined) ~= "string" or #declined > 120 then
		declined = nil
	end

	r.pending[uid] = true
	local display, filterStatus = filterForBroadcast(text, uid)
	r.pending[uid] = nil
	if round ~= r or r.closed then return end -- раунд уже закрыт, пока фильтровали

	local match = AnswerMatcher.match(r.index, text)
	r.submissions[uid] = {
		text = text,
		display = display,
		filterStatus = filterStatus,
		match = match,
		declined = declined and AnswerMatcher.key(declined) or nil,
	}

	SubmitResultEvent:FireClient(player, { ok = true, display = display })

	-- все ответили → закрываем раньше
	local everyone = true
	for _, p in ipairs(Players:GetPlayers()) do
		if not r.submissions[p.UserId] then
			everyone = false
			break
		end
	end
	if everyone then
		r.endsAt = math.min(r.endsAt, now() + Config.EARLY_END_GRACE)
	end
	sendProgress()
end)

-- ─────────────────────────────────────────────────────────────────────────────
-- Подсчёт очков
-- ─────────────────────────────────────────────────────────────────────────────

local function scoreRound(r)
	local stats = RarityService.get(r.question.id)
	local tally = { total = 0, counts = {}, unknown = {} }
	local results = {}
	local answeredIds: { [string]: boolean } = {}

	-- сколько раз каждый незнакомый ключ встретился в раунде
	local sameKey: { [string]: number } = {}
	for _, sub in pairs(r.submissions) do
		sameKey[sub.match.key] = (sameKey[sub.match.key] or 0) + 1
	end

	for _, player in ipairs(r.participants) do
		local uid = player.UserId
		local sub = r.submissions[uid]
		local res: { [string]: any } = {
			userId = uid,
			name = player.DisplayName,
			username = player.Name,
		}

		if not sub then
			-- правило нуля: нет ответа — 0 очков
			res.noAnswer = true
			res.points = 0
			res.tier = 0
		else
			local m = sub.match
			local entry = m.entry
			local score: number? = nil
			local fuzzy = (m.kind == "typo" or m.kind == "translation") and m.distance > 0
			local declinedThis = entry and sub.declined ~= nil and sub.declined == entry.id

			if entry and not (fuzzy and declinedThis) then
				-- известный ответ (точно, синоним, перевод, или опечатка — игрок не отказался)
				score = RarityService.scoreKnown(r.index, entry, stats)
				res.answer = entry.canonical
				res.corrected = fuzzy or m.kind == "translation"
				tally.counts[entry.id] = (tally.counts[entry.id] or 0) + 1
				tally.total += 1
				answeredIds[entry.id] = true
			else
				local key = m.key
				if sub.filterStatus == "masked" or not RarityService.isPlausible(key) then
					res.flag = "junk"
					res.points = Config.JUNK_POINTS
					res.tier = 1
				elseif r.question.strict then
					res.flag = "miss"
					res.points = Config.MISS_POINTS
					res.tier = 1
				else
					local remoteChecked = false
					if Config.API_BASE_URL ~= "" and Config.USE_REMOTE_VALIDATION then
						local ok, resp = pcall(function()
							return HttpService:RequestAsync({
								Url = Config.API_BASE_URL .. "/api/validate-answer",
								Method = "POST",
								Headers = { ["Content-Type"] = "application/json" },
								Body = HttpService:JSONEncode({
									questionId = r.question.id,
									prompt = r.question.prompt,
									category = r.question.category,
									answer = sub.text,
								}),
							})
						end)
						if ok and resp and resp.Success then
							local decOk, data = pcall(function()
								return HttpService:JSONDecode(resp.Body)
							end)
							if decOk and type(data) == "table" then
								remoteChecked = true
								if data.valid == false then
									res.flag = "miss"
									res.points = Config.MISS_POINTS
									res.tier = 1
								else
									score = math.clamp(tonumber(data.tier) or 4, 3, 6)
								end
							end
						end
					end

					if not remoteChecked or score == nil then
						if res.flag ~= "miss" then
							score = RarityService.scoreUnknown(key, stats, sameKey[key] or 1)
						end
					end
					if score and entry and declinedThis then
						-- игрок отказался от исправления: не даём «заработать» на опечатке
						local known = RarityService.scoreKnown(r.index, entry, stats)
						score = math.min(score :: number, known + 1)
					end
					if res.flag ~= "miss" then
						tally.unknown[key] = (tally.unknown[key] or 0) + 1
						tally.total += 1
					end
				end
				res.answer = sub.display
			end

			if score then
				local tier, points = Tiers.resolve(score)
				res.tier = tier
				res.points = math.max(points, 1)
			end
		end

		scores[uid] = (scores[uid] or 0) + res.points
		res.total = scores[uid]
		table.insert(results, res)
	end

	-- по возрастанию очков — интрига до последней карточки
	table.sort(results, function(a, b)
		if a.points == b.points then
			return a.userId < b.userId
		end
		return a.points < b.points
	end)

	RarityService.commit(r.question.id, tally)
	return results, answeredIds
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Фазы
-- ─────────────────────────────────────────────────────────────────────────────

local function waitUntil(t: number)
	while now() < t do
		task.wait(0.1)
	end
end

local function standings(deltaByUser: { [number]: { delta: number, tier: number } }?)
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local d = deltaByUser and deltaByUser[p.UserId]
		table.insert(list, {
			userId = p.UserId,
			name = p.DisplayName,
			total = scores[p.UserId] or 0,
			delta = d and d.delta or 0,
			tier = d and d.tier or 0,
		})
	end
	table.sort(list, function(a, b)
		if a.total == b.total then
			return a.name < b.name
		end
		return a.total > b.total
	end)
	return list
end

local function playRound(roundNumber: number, totalRounds: number, question)
	local index = Questions.getIndex(question)
	task.spawn(RarityService.load, question.id) -- освежаем глобальную статистику, пока идёт интро

	local base = {
		round = roundNumber,
		totalRounds = totalRounds,
		category = question.category,
		prompt = question.prompt,
		hint = question.hint,
		strict = question.strict == true,
		roundSeconds = Config.ROUND_SECONDS,
	}

	-- Intro
	local introEnds = now() + Config.INTRO_SECONDS
	local intro = table.clone(base)
	intro.phase = "Intro"
	intro.endsAt = introEnds
	broadcast(intro)
	waitUntil(introEnds)

	-- Answering
	round = {
		question = question,
		index = index,
		submissions = {},
		pending = {},
		endsAt = now() + Config.ROUND_SECONDS,
		closed = false,
	}
	local answering = table.clone(base)
	answering.phase = "Answering"
	answering.endsAt = round.endsAt
	broadcast(answering)
	sendProgress()

	while now() < round.endsAt + Config.LATE_SUBMIT_TOLERANCE do
		task.wait(0.1)
	end
	-- даём фильтру текста дописать «висящие» ответы (до 1.5 с)
	local pendingDeadline = os.clock() + 1.5
	while next(round.pending) and os.clock() < pendingDeadline do
		task.wait(0.05)
	end
	round.closed = true

	round.participants = Players:GetPlayers()
	local results, answeredIds = scoreRound(round)
	local rare = Questions.rareExamples(question, answeredIds, 3)

	local deltas = {}
	for _, res in ipairs(results) do
		deltas[res.userId] = { delta = res.points, tier = res.tier }
		local p = Players:GetPlayerByUserId(res.userId)
		if p then
			setScore(p, scores[res.userId] or 0)
		end
	end

	-- Reveal
	local revealDuration = math.max(
		Config.REVEAL_MIN_SECONDS,
		#results * Config.REVEAL_STEP_SECONDS + Config.REVEAL_TAIL_SECONDS
	)
	local reveal = table.clone(base)
	reveal.phase = "Reveal"
	reveal.results = results
	reveal.rare = rare
	reveal.stepSeconds = Config.REVEAL_STEP_SECONDS
	reveal.endsAt = now() + revealDuration
	broadcast(reveal)
	round = nil
	waitUntil(reveal.endsAt)

	-- Leaderboard
	local isFinal = roundNumber >= totalRounds
	local board = table.clone(base)
	board.phase = "Leaderboard"
	board.final = isFinal
	board.standings = standings(deltas)
	board.endsAt = now() + (isFinal and Config.FINAL_SECONDS or Config.LEADERBOARD_SECONDS)
	broadcast(board)
	waitUntil(board.endsAt)
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Главный цикл
-- ─────────────────────────────────────────────────────────────────────────────

local function resetScores()
	table.clear(scores)
	for _, p in ipairs(Players:GetPlayers()) do
		setScore(p, 0)
	end
end

task.spawn(function()
	Questions.syncFromRemote()
	while true do
		if #Players:GetPlayers() < Config.MIN_PLAYERS then
			broadcast({ phase = "Waiting" })
			repeat
				task.wait(1)
			until #Players:GetPlayers() >= Config.MIN_PLAYERS
		end

		local endsAt = now() + Config.INTERMISSION_SECONDS
		broadcast({ phase = "Intermission", endsAt = endsAt })
		waitUntil(endsAt)

		if #Players:GetPlayers() >= Config.MIN_PLAYERS then
			resetScores()
			local questions = Questions.pickMatch(Config.ROUNDS_PER_MATCH, Config.WARMUP_FIRST, Config.RECENT_QUESTION_MEMORY)
			for i, q in ipairs(questions) do
				if #Players:GetPlayers() == 0 then break end
				local ok, err = pcall(playRound, i, #questions, q)
				if not ok then
					warn("[BallKnowledge] Ошибка раунда:", err)
					round = nil
					task.wait(2)
				end
			end
		end
	end
end)
