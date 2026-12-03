-- RarityService · гибридная редкость
--   итоговый score = static * 0.7 + frequency * 0.3   (доля динамики растёт с числом ответов)
--   затем жёсткий clamp в [minTier, maxTier] группы → «Собака» никогда не станет «Сигмой»,
--   а «Горный козёл» никогда не упадёт до «Собаки».
--
-- Статистика в DataStore, один ключ на вопрос:
--   q_<questionId> = { total = N, counts = { [answerId] = n }, unknown = { [normalizedText] = n } }

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("BallKnowledge")
local Config = require(Shared:WaitForChild("Config"))
local Tiers = require(Shared:WaitForChild("Tiers"))

local RarityService = {}

local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(Config.DATASTORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[BallKnowledge] DataStore недоступен — статистика только в памяти сервера:", result)
	end
end

local cache: { [string]: any } = {}
local warnedOnce = false

local function emptyStats()
	return { total = 0, counts = {}, unknown = {} }
end

local function sanitize(data: any)
	local s = emptyStats()
	if type(data) ~= "table" then return s end
	s.total = tonumber(data.total) or 0
	if type(data.counts) == "table" then
		for k, v in pairs(data.counts) do
			if type(k) == "string" and tonumber(v) then s.counts[k] = tonumber(v) end
		end
	end
	if type(data.unknown) == "table" then
		for k, v in pairs(data.unknown) do
			if type(k) == "string" and tonumber(v) then s.unknown[k] = tonumber(v) end
		end
	end
	return s
end

local function storeKey(questionId: string): string
	return "q_" .. questionId
end

-- Загрузить (или обновить из DataStore) статистику вопроса. Безопасно вызывать каждый раунд.
function RarityService.load(questionId: string)
	if store then
		local ok, data = pcall(function()
			return (store :: DataStore):GetAsync(storeKey(questionId))
		end)
		if ok then
			cache[questionId] = sanitize(data)
		elseif not warnedOnce then
			warnedOnce = true
			warn("[BallKnowledge] GetAsync не удался (в Studio включите API Services). Используем кеш:", data)
		end
	end
	cache[questionId] = cache[questionId] or emptyStats()
	return cache[questionId]
end

function RarityService.get(questionId: string)
	return cache[questionId] or emptyStats()
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Математика
-- ─────────────────────────────────────────────────────────────────────────────

local function groupBounds(group): (number, number, number)
	local base = group.tier
	local minT = group.minTier or math.max(1, math.floor(base) - 1)
	local maxT = group.maxTier or math.min(Tiers.COUNT, math.ceil(base) + 1)
	return base, minT, maxT
end

-- Доля ответов → «частотный тир» на логарифмической шкале (1 … 8)
local function frequencyTier(share: number): number
	if share <= 0 then return Tiers.COUNT end
	local hi = math.log(Config.FREQ_SHARE_COMMON)
	local lo = math.log(Config.FREQ_SHARE_RARE)
	local t = (hi - math.log(share)) / (hi - lo)
	return 1 + (Tiers.COUNT - 1) * math.clamp(t, 0, 1)
end

local function dynamicWeight(total: number): number
	return Config.DYNAMIC_WEIGHT * math.clamp(total / Config.FULL_CONFIDENCE_SAMPLES, 0, 1)
end

-- Score известного ответа. Считается по ГРУППЕ: все ответы группы получают одинаковые очки.
function RarityService.scoreKnown(index, entry, stats): number
	local group = entry.group
	local base, minT, maxT = groupBounds(group)
	local score = base
	local total = stats.total
	if total > 0 then
		local ids = index.groupIds[entry.groupIndex]
		local sum = 0
		for _, id in ipairs(ids) do
			sum += stats.counts[id] or 0
		end
		local share = (sum / #ids) / total -- средняя доля одного ответа группы
		local w = dynamicWeight(total)
		score = base * (1 - w) + frequencyTier(share) * w
	end
	return math.clamp(score, minT - 0.49, maxT + 0.49)
end

-- Стабильный псевдослучайный сдвиг [-0.4; 0.4] от текста — одинаковый текст = одинаковые очки
local function stableJitter(key: string): number
	local h = 7
	for i = 1, #key do
		h = (h * 31 + string.byte(key, i)) % 100003
	end
	return (h % 81) / 100 - 0.4
end

-- Валидный, но неизвестный словарю ответ: тир 3–5 по длине и уникальности
function RarityService.scoreUnknown(key: string, stats, sameInRound: number): number
	local len = utf8.len(key) or #key
	local tier = Config.UNKNOWN_TIER_MIN
	if len >= 8 then
		tier += 1
	end
	local seenGlobally = stats.unknown[key] or 0
	if sameInRound <= 1 and seenGlobally < 3 then
		tier += 1
	end
	tier = math.clamp(tier, Config.UNKNOWN_TIER_MIN, Config.UNKNOWN_TIER_MAX)
	return tier + stableJitter(key)
end

local VOWELS = {}
for _, v in ipairs({ "а", "е", "и", "о", "у", "ы", "э", "ю", "я", "a", "e", "i", "o", "u", "y" }) do
	VOWELS[utf8.codepoint(v)] = true
end

-- Простая эвристика «похоже на слово», чтобы не награждать «ывапролд»
function RarityService.isPlausible(key: string): boolean
	local len = utf8.len(key)
	if not len or len < 2 then return false end
	local vowels, consonantRun, maxRun, sameRun, lastCp, digits = 0, 0, 0, 0, -1, 0
	for _, cp in utf8.codes(key) do
		if cp >= 0x30 and cp <= 0x39 then
			digits += 1
			consonantRun = 0
		elseif VOWELS[cp] then
			vowels += 1
			consonantRun = 0
		else
			consonantRun += 1
			if consonantRun > maxRun then maxRun = consonantRun end
		end
		if cp == lastCp then
			sameRun += 1
			if sameRun >= 2 then return false end -- ааа
		else
			sameRun = 0
		end
		lastCp = cp
	end
	if digits == len then return false end
	if vowels == 0 then return false end
	if maxRun >= 5 then return false end
	if len >= 6 and vowels / len < 0.2 then return false end
	return true
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Запись статистики (1 UpdateAsync на раунд)
-- ─────────────────────────────────────────────────────────────────────────────

local function trimUnknown(unknown: { [string]: number })
	local arr = {}
	for k, v in pairs(unknown) do
		table.insert(arr, { k = k, v = v })
	end
	if #arr <= Config.MAX_UNKNOWN_KEYS then return unknown end
	table.sort(arr, function(a, b)
		return a.v > b.v
	end)
	local out = {}
	for i = 1, Config.MAX_UNKNOWN_KEYS do
		out[arr[i].k] = arr[i].v
	end
	return out
end

local function merge(into, tally)
	into.total += tally.total
	for id, n in pairs(tally.counts) do
		into.counts[id] = (into.counts[id] or 0) + n
	end
	for k, n in pairs(tally.unknown) do
		into.unknown[k] = (into.unknown[k] or 0) + n
	end
	into.unknown = trimUnknown(into.unknown)
	return into
end

-- tally = { total = n, counts = {...}, unknown = {...} }
function RarityService.commit(questionId: string, tally)
	if tally.total <= 0 then return end
	-- локальный кеш обновляем сразу, чтобы следующий раунд видел данные даже без DataStore
	cache[questionId] = merge(cache[questionId] or emptyStats(), tally)
	if not store then return end
	task.spawn(function()
		local ok, err = pcall(function()
			(store :: DataStore):UpdateAsync(storeKey(questionId), function(old)
				return merge(sanitize(old), tally)
			end)
		end)
		if not ok and not warnedOnce then
			warnedOnce = true
			warn("[BallKnowledge] UpdateAsync не удался:", err)
		end
	end)
end

return RarityService
