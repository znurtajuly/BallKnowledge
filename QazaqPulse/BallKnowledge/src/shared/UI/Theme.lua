-- Theme · визуальный язык «студийное шоу × iOS»
-- Никаких кислотных радуг: нейтральная база, цвет — только для тиров редкости.

local Theme = {}

local function hex(h: string): Color3
	return Color3.fromHex(h)
end

Theme.Color = {
	Ink = hex("14161D"), -- основной тёмный (текст на светлом, тёмные карточки, затемнение)
	Paper = hex("F4F5F8"), -- молочно-дымчатая карточка
	White = hex("FFFFFF"),
	Snow = hex("F8F9FA"), -- текст на тёмном
	Muted = hex("6B7180"), -- вторичный текст на светлом
	MutedDark = hex("A6ACB8"), -- вторичный текст на тёмном
	Field = hex("FFFFFF"), -- поле ввода
	Danger = hex("F43F5E"),
	Gold = hex("EAB308"),
}

-- Прозрачности (Roblox: 0 = непрозрачно)
Theme.Alpha = {
	Card = 0.1, -- светлая карточка: #F4F5F8 на 90 %
	Dark = 0.16, -- тёмная «дымчатая» плашка
	Glass = 0.9, -- белое стекло 10 % поверх затемнения
	Dim = 0.55, -- затемнение сцены на интро/таблице
	DimLight = 0.78, -- лёгкое затемнение во время ответа
	StrokeLight = 0.86, -- контур на светлом
	StrokeDark = 0.84, -- контур на тёмном
}

local MONTSERRAT = "rbxasset://fonts/families/Montserrat.json"
Theme.Font = {
	ExtraBold = Font.new(MONTSERRAT, Enum.FontWeight.ExtraBold),
	Bold = Font.new(MONTSERRAT, Enum.FontWeight.Bold),
	SemiBold = Font.new(MONTSERRAT, Enum.FontWeight.SemiBold),
	Medium = Font.new(MONTSERRAT, Enum.FontWeight.Medium),
}

Theme.Radius = {
	Card = UDim.new(0, 18),
	Inner = UDim.new(0, 14),
	Pill = UDim.new(1, 0),
}

Theme.StrokeThickness = 1.5

Theme.Size = {
	Caption = 13,
	Body = 15,
	Title = 22,
	Display = 34,
}

-- Пружины в стиле iOS: response (сек) + dampingFraction
Theme.Spring = {
	Snappy = { response = 0.26, damping = 0.78 }, -- кнопки
	Bouncy = { response = 0.48, damping = 0.64 }, -- появление карточек
	Smooth = { response = 0.42, damping = 1.0 }, -- прозрачность, затемнение
	Gentle = { response = 0.62, damping = 0.86 }, -- перестановки в таблице
}

return Theme
