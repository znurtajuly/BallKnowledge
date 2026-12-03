-- AnswerMatcher · распознавание ответов для ВСЕХ категорий
--   • нормализация: регистр (кириллица и латиница), «ё» → «е», диакритика, пунктуация, пробелы/дефисы
--   • словарь синонимов и английских переводов (из QuestionsModule) + автотранслитерация
--   • фамилии из многословных ответов как автоматические алиасы (если однозначны)
--   • расстояние Левенштейна (1–3 символа в зависимости от длины) для опечаток
--
-- Использование:
--   local index = AnswerMatcher.buildIndex(question)
--   local m = AnswerMatcher.match(index, "Grny Kozel")
--   --> { kind = "translation", canonical = "Горный козёл", distance = 2, entry = ... }
--
-- kind:
--   "exact"       — совпало с каноническим русским написанием
--   "alias"       — совпало с русским синонимом (подсказка не нужна)
--   "translation" — английский термин / латиница (нужна подсказка)
--   "typo"        — опечатка в кириллице (нужна подсказка)
--   "none"        — ничего похожего
--   "empty"       — пустой ввод

local AnswerMatcher = {}

-- ─────────────────────────────────────────────────────────────────────────────
-- Нормализация
-- ─────────────────────────────────────────────────────────────────────────────

local LATIN_FOLD: { [number]: string } = {
	[0xDF] = "ss", [0xE6] = "ae", [0xE7] = "c", [0xF0] = "d", [0xF1] = "n",
	[0xF8] = "o", [0xFD] = "y", [0xFF] = "y",
	[0x107] = "c", [0x10D] = "c", [0x111] = "d", [0x119] = "e", [0x11B] = "e",
	[0x142] = "l", [0x144] = "n", [0x148] = "n", [0x159] = "r", [0x15B] = "s",
	[0x161] = "s", [0x165] = "t", [0x16F] = "u", [0x17A] = "z", [0x17C] = "z", [0x17E] = "z",
}
for cp = 0xE0, 0xE5 do LATIN_FOLD[cp] = "a" end
for cp = 0xE8, 0xEB do LATIN_FOLD[cp] = "e" end
for cp = 0xEC, 0xEF do LATIN_FOLD[cp] = "i" end
for cp = 0xF2, 0xF6 do LATIN_FOLD[cp] = "o" end
for cp = 0xF9, 0xFC do LATIN_FOLD[cp] = "u" end
-- заглавные из Latin Extended-A (строчные уже в таблице)
for upper, lower in pairs({
	[0x106] = 0x107, [0x10C] = 0x10D, [0x110] = 0x111, [0x118] = 0x119, [0x11A] = 0x11B,
	[0x141] = 0x142, [0x143] = 0x144, [0x147] = 0x148, [0x158] = 0x159, [0x15A] = 0x15B,
	[0x160] = 0x161, [0x164] = 0x165, [0x16E] = 0x16F, [0x179] = 0x17A, [0x17B] = 0x17C, [0x17D] = 0x17E,
}) do
	LATIN_FOLD[upper] = LATIN_FOLD[lower]
end

-- символы, которые просто выкидываются (не разделяют слова): апострофы
local DROP: { [number]: boolean } = { [0x27] = true, [0x60] = true, [0x2019] = true, [0x2018] = true, [0xB4] = true }

local function lowerCodepoint(cp: number): number
	if cp >= 0x41 and cp <= 0x5A then return cp + 32 end -- A–Z
	if cp >= 0x410 and cp <= 0x42F then return cp + 0x20 end -- А–Я
	if cp == 0x401 or cp == 0x451 then return 0x435 end -- Ё/ё → е
	if cp >= 0xC0 and cp <= 0xDE and cp ~= 0xD7 then return cp + 0x20 end -- Latin-1 upper
	return cp
end

local function isWordChar(cp: number): boolean
	return (cp >= 0x61 and cp <= 0x7A) or (cp >= 0x30 and cp <= 0x39) or (cp >= 0x430 and cp <= 0x44F)
end

-- "  Горный-КОЗЁЛ!! " → "горный козел"
function AnswerMatcher.normalizeWords(text: string): string
	if type(text) ~= "string" then return "" end
	local out = {}
	local pendingSpace = false
	local ok = pcall(function()
		for _, raw in utf8.codes(text) do
			local cp = lowerCodepoint(raw)
			if DROP[cp] then
				continue
			end
			local folded = LATIN_FOLD[cp]
			if folded then
				if pendingSpace and #out > 0 then table.insert(out, " ") end
				pendingSpace = false
				table.insert(out, folded)
			elseif isWordChar(cp) then
				if pendingSpace and #out > 0 then table.insert(out, " ") end
				pendingSpace = false
				table.insert(out, utf8.char(cp))
			else
				pendingSpace = true
			end
		end
	end)
	if not ok then
		-- битый UTF-8: грубый ASCII-фолбэк
		return (string.gsub(string.lower(text), "[^%w]+", " "):gsub("^%s+", ""):gsub("%s+$", ""))
	end
	return table.concat(out)
end

-- Ключ сравнения: нормализованный текст без пробелов ("сан-сиро" == "сан сиро" == "сансиро")
function AnswerMatcher.key(text: string): string
	return (string.gsub(AnswerMatcher.normalizeWords(text), " ", ""))
end

function AnswerMatcher.isLatin(key: string): boolean
	local latin, cyr = 0, 0
	local ok = pcall(function()
		for _, cp in utf8.codes(key) do
			if cp >= 0x61 and cp <= 0x7A then
				latin += 1
			elseif cp >= 0x430 and cp <= 0x44F then
				cyr += 1
			end
		end
	end)
	return ok and latin > cyr
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Транслитерация (кириллица → латиница), две схемы
-- ─────────────────────────────────────────────────────────────────────────────

local TRANSLIT_A: { [string]: string } = {
	["а"] = "a", ["б"] = "b", ["в"] = "v", ["г"] = "g", ["д"] = "d", ["е"] = "e", ["ж"] = "zh",
	["з"] = "z", ["и"] = "i", ["й"] = "y", ["к"] = "k", ["л"] = "l", ["м"] = "m", ["н"] = "n",
	["о"] = "o", ["п"] = "p", ["р"] = "r", ["с"] = "s", ["т"] = "t", ["у"] = "u", ["ф"] = "f",
	["х"] = "kh", ["ц"] = "ts", ["ч"] = "ch", ["ш"] = "sh", ["щ"] = "sch", ["ъ"] = "", ["ы"] = "y",
	["ь"] = "", ["э"] = "e", ["ю"] = "yu", ["я"] = "ya",
}
-- «упрощённая» схема — ближе к тому, как реально пишут латиницей (h, c/z, j)
local TRANSLIT_B: { [string]: string } = table.clone(TRANSLIT_A)
TRANSLIT_B["х"] = "h"
TRANSLIT_B["ц"] = "c"
TRANSLIT_B["й"] = "i"
TRANSLIT_B["ж"] = "j"
TRANSLIT_B["ю"] = "u"
TRANSLIT_B["я"] = "a"
TRANSLIT_B["щ"] = "sh"

local function transliterateWith(map: { [string]: string }, key: string): string
	local out = {}
	local ok = pcall(function()
		for _, cp in utf8.codes(key) do
			local ch = utf8.char(cp)
			table.insert(out, map[ch] or ch)
		end
	end)
	return ok and table.concat(out) or key
end

function AnswerMatcher.transliterate(key: string): string
	return transliterateWith(TRANSLIT_A, key)
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Левенштейн по кодпоинтам с ранним выходом
-- ─────────────────────────────────────────────────────────────────────────────

local function toCodes(s: string): { number }
	local t = {}
	pcall(function()
		for _, cp in utf8.codes(s) do
			table.insert(t, cp)
		end
	end)
	return t
end

-- Возвращает расстояние или maxDist + 1, если оно больше maxDist
function AnswerMatcher.levenshtein(a: { number }, b: { number }, maxDist: number): number
	local n, m = #a, #b
	if math.abs(n - m) > maxDist then return maxDist + 1 end
	if n == 0 then return m end
	if m == 0 then return n end
	local prev = table.create(m + 1, 0)
	local cur = table.create(m + 1, 0)
	for j = 0, m do prev[j + 1] = j end
	for i = 1, n do
		cur[1] = i
		local rowMin = cur[1]
		local ai = a[i]
		for j = 1, m do
			local cost = (ai == b[j]) and 0 or 1
			local v = math.min(prev[j + 1] + 1, cur[j] + 1, prev[j] + cost)
			cur[j + 1] = v
			if v < rowMin then rowMin = v end
		end
		if rowMin > maxDist then return maxDist + 1 end
		prev, cur = cur, prev
	end
	return prev[m + 1]
end

-- Допустимое число опечаток в зависимости от длины ключа
local function typoLimit(len: number, latin: boolean): number
	local limit
	if len <= 3 then
		limit = 0
	elseif len <= 5 then
		limit = 1
	elseif len <= 9 then
		limit = 2
	else
		limit = 3
	end
	-- транслит сам по себе «шумный» (kh/h, ts/z, y/j) — даём +1
	if latin and len >= 6 then limit += 1 end
	return limit
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Индекс вопроса
-- ─────────────────────────────────────────────────────────────────────────────

export type Entry = {
	id: string, -- ключ статистики (нормализованное каноническое имя)
	canonical: string, -- красивое русское написание
	groupIndex: number,
	group: any,
}

export type Index = {
	entries: { Entry },
	exact: { [string]: { entry: Entry, kind: string } },
	keys: { { key: string, codes: { number }, len: number, latin: boolean, entry: Entry } },
	groupIds: { { string } },
}

local function addKey(index: Index, key: string, entry: Entry, kind: string)
	if key == "" then return end
	if index.exact[key] then return end -- первый добавленный побеждает (канон раньше алиасов)
	index.exact[key] = { entry = entry, kind = kind }
	local codes = toCodes(key)
	table.insert(index.keys, {
		key = key,
		codes = codes,
		len = #codes,
		latin = AnswerMatcher.isLatin(key),
		entry = entry,
	})
end

function AnswerMatcher.buildIndex(question: any): Index
	local index: Index = { entries = {}, exact = {}, keys = {}, groupIds = {} }
	local surnameCandidates: { [string]: { [Entry]: boolean } } = {}

	-- 1-й проход: канонические имена (чтобы они всегда побеждали коллизии)
	local pending: { { entry: Entry, strings: { string } } } = {}
	for gi, group in ipairs(question.groups) do
		index.groupIds[gi] = {}
		for _, answer in ipairs(group.answers) do
			local canonical = answer[1]
			local entry: Entry = {
				id = AnswerMatcher.key(canonical),
				canonical = canonical,
				groupIndex = gi,
				group = group,
			}
			table.insert(index.entries, entry)
			table.insert(index.groupIds[gi], entry.id)
			addKey(index, entry.id, entry, "exact")
			table.insert(pending, { entry = entry, strings = answer })
		end
	end

	-- 2-й проход: синонимы, переводы, транслит
	for _, p in ipairs(pending) do
		for i, s in ipairs(p.strings) do
			local k = AnswerMatcher.key(s)
			local latin = AnswerMatcher.isLatin(k)
			if i > 1 then
				addKey(index, k, p.entry, latin and "translation" or "alias")
			end
			if not latin then
				-- автоматический транслит всех русских написаний
				addKey(index, transliterateWith(TRANSLIT_A, k), p.entry, "translation")
				addKey(index, transliterateWith(TRANSLIT_B, k), p.entry, "translation")
			end
			-- фамилия / последнее слово как кандидат в алиасы
			local words = string.split(AnswerMatcher.normalizeWords(s), " ")
			if #words >= 2 then
				local last = words[#words]
				if (utf8.len(last) or 0) >= 4 then
					surnameCandidates[last] = surnameCandidates[last] or {}
					surnameCandidates[last][p.entry] = true
				end
			end
		end
	end

	-- 3-й проход: однозначные фамилии
	for last, set in pairs(surnameCandidates) do
		local only: Entry? = nil
		local count = 0
		for e in pairs(set) do
			only = e
			count += 1
		end
		if count == 1 and only then
			local latin = AnswerMatcher.isLatin(last)
			addKey(index, last, only, latin and "translation" or "alias")
			if not latin then
				addKey(index, transliterateWith(TRANSLIT_A, last), only, "translation")
				addKey(index, transliterateWith(TRANSLIT_B, last), only, "translation")
			end
		end
	end

	return index
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Поиск
-- ─────────────────────────────────────────────────────────────────────────────

export type MatchResult = {
	kind: string,
	key: string,
	entry: Entry?,
	canonical: string?,
	distance: number,
}

function AnswerMatcher.match(index: Index, text: string): MatchResult
	local k = AnswerMatcher.key(text)
	if k == "" then
		return { kind = "empty", key = k, distance = 0 }
	end

	local hit = index.exact[k]
	if hit then
		return { kind = hit.kind, key = k, entry = hit.entry, canonical = hit.entry.canonical, distance = 0 }
	end

	local inputLatin = AnswerMatcher.isLatin(k)
	local codes = toCodes(k)
	local n = #codes
	local best: any = nil
	local bestD = math.huge

	for _, rec in ipairs(index.keys) do
		if rec.latin == inputLatin then
			-- лимит считаем по более короткой строке — так короткие слова не «слипаются»
			local limit = typoLimit(math.min(n, rec.len), inputLatin)
			if bestD ~= math.huge then
				limit = math.min(limit, bestD - 1)
			end
			if limit >= 1 and math.abs(rec.len - n) <= limit then
				local d = AnswerMatcher.levenshtein(codes, rec.codes, limit)
				if d <= limit and d < bestD then
					best, bestD = rec, d
					if d == 1 then break end
				end
			end
		end
	end

	if best then
		return {
			kind = inputLatin and "translation" or "typo",
			key = k,
			entry = best.entry,
			canonical = best.entry.canonical,
			distance = bestD,
		}
	end
	return { kind = "none", key = k, distance = 0 }
end

-- Нужно ли показывать плашку «Вы имели в виду …?»
function AnswerMatcher.shouldSuggest(result: MatchResult): boolean
	return result.kind == "typo" or result.kind == "translation"
end

return AnswerMatcher
