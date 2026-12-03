--!strict
-- 8 тиров редкости. Очки намеренно «некруглые».
-- score — непрерывное значение 0.51…8.49: целая часть = тир, дробная сдвигает очки внутри тира.

export type Tier = {
	id: number,
	key: string,
	name: string,
	points: number,
	spread: number,
	color: Color3,
	color2: Color3?,
}

local function hex(h: string): Color3
	return Color3.fromHex(h)
end

local list: { Tier } = {
	{ id = 1, key = "expected", name = "Ожидаемо", points = 114, spread = 34, color = hex("8E95A5") },
	{ id = 2, key = "common", name = "Классика", points = 235, spread = 56, color = hex("3B82F6") },
	{ id = 3, key = "notbad", name = "Неплохо", points = 368, spread = 64, color = hex("06B6D4") },
	{ id = 4, key = "intheknow", name = "В теме", points = 512, spread = 48, color = hex("10B981") },
	{ id = 5, key = "underground", name = "Андерграунд", points = 624, spread = 44, color = hex("F59E0B") },
	{ id = 6, key = "legendary", name = "Легенда", points = 738, spread = 56, color = hex("F97316") },
	{ id = 7, key = "sigma", name = "Сигма", points = 874, spread = 62, color = hex("8B5CF6") },
	{ id = 8, key = "cooked", name = "Cooked", points = 982, spread = 30, color = hex("F43F5E"), color2 = hex("EAB308") },
}

local Tiers = {}
Tiers.list = list
Tiers.COUNT = #list

-- Особые ярлыки (это НЕ тиры — у них цвет тира 1, но свой текст)
Tiers.MISS_LABEL = "Мимо"
Tiers.NO_ANSWER_LABEL = "Нет ответа"

function Tiers.get(id: number): Tier
	return list[math.clamp(math.floor(id), 1, #list)]
end

-- Непрерывный score → (tier, points)
function Tiers.resolve(score: number): (number, number)
	local tier = math.clamp(math.floor(score + 0.5), 1, #list)
	local t = list[tier]
	local frac = math.clamp(score - tier, -0.49, 0.49)
	local points = t.points + math.floor(frac * t.spread + 0.5)
	return tier, points
end

return table.freeze(Tiers)
