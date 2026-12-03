-- QuestionsModule · база вопросов на общие и СНГ-темы (ServerStorage — клиент не видит тиры)
--
-- Формат группы:  G(tier, { {"Канон", "синоним", "English", ...}, ... }, { min = ?, max = ? })
--   • все ответы ВНУТРИ одной группы логически равны по редкости → одинаковый вес и одинаковые очки
--   • min / max — жёсткие рамки тира (anti-inflation). По умолчанию tier ± 1.
--   • первая строка — каноническое русское написание (его видят игроки и в него исправляются опечатки)
--   • английские варианты и альтернативные написания — следующими строками;
--     транслит и фамилии из многословных имён добавляются автоматически (AnswerMatcher)
--
-- strict = true  → закрытый список (все верные ответы перечислены). Незнакомый ответ = «Мимо» (93 очка).
-- strict = false → открытый вопрос: незнакомый правдоподобный ответ получает тир 3–5.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("BallKnowledge")
local Config = require(Shared:WaitForChild("Config"))
local AnswerMatcher = require(Shared:WaitForChild("AnswerMatcher"))

local function G(tier: number, answers: { { string } }, bounds: { min: number?, max: number? }?)
	return {
		tier = tier,
		minTier = bounds and bounds.min or nil,
		maxTier = bounds and bounds.max or nil,
		answers = answers,
	}
end

local list = {
	---------------------------------------------------------------------------
	{
		id = "pets",
		category = "Животные",
		prompt = "Назови домашнего питомца",
		hint = "От классики до экзотики",
		strict = false,
		groups = {
			G(1, {
				{ "Кот", "Кошка", "Котик", "Cat", "Kitty" },
				{ "Собака", "Пёс", "Пёсик", "Dog", "Puppy" },
			}, { min = 1, max = 2 }),
			G(2, {
				{ "Хомяк", "Хомячок", "Hamster" },
				{ "Попугай", "Попугайчик", "Parrot" },
				{ "Рыбки", "Рыбка", "Fish" },
			}),
			G(3, {
				{ "Морская свинка", "Guinea pig" },
				{ "Кролик", "Rabbit", "Bunny" },
				{ "Черепаха", "Turtle", "Tortoise" },
			}),
			G(4, {
				{ "Шиншилла", "Chinchilla" },
				{ "Крыса", "Крыска", "Rat" },
				{ "Канарейка", "Canary" },
			}),
			G(5, {
				{ "Хорёк", "Ferret" },
				{ "Ящерица", "Игуана", "Lizard", "Iguana" },
				{ "Змея", "Snake" },
			}),
			G(6, {
				{ "Ёж", "Ёжик", "Hedgehog" },
				{ "Енот", "Raccoon" },
				{ "Улитка", "Ахатина", "Snail" },
				{ "Коза", "Козёл", "Goat" },
			}),
			G(7, {
				{ "Паук", "Тарантул", "Spider", "Tarantula" },
				{ "Мини-пиг", "Свинья", "Mini pig", "Pig" },
				{ "Капибара", "Capybara" },
			}),
			G(8, {
				{ "Горный козёл", "Mountain goat" },
				{ "Альпака", "Alpaca" },
				{ "Лиса", "Fox" },
				{ "Аксолотль", "Axolotl" },
			}, { min = 6 }),
		},
	},
	---------------------------------------------------------------------------
	{
		id = "cis_games",
		category = "Игры",
		prompt = "Назови культовую компьютерную или мобильную игру",
		hint = "В которую играли все в СНГ",
		strict = false,
		groups = {
			G(1, {
				{ "Майнкрафт", "Minecraft", "MC" },
				{ "КС", "КС ГО", "КС 2", "CS", "CS GO", "CS2", "Counter-Strike" },
				{ "Роблокс", "Roblox" },
			}),
			G(2, {
				{ "ГТА", "ГТА 5", "ГТА Сан-Андреас", "GTA", "GTA 5", "GTA SA" },
				{ "Дота", "Дота 2", "Dota", "Dota 2" },
				{ "Бравл Старс", "Brawl Stars" },
			}),
			G(3, {
				{ "Ведьмак 3", "Ведьмак", "The Witcher 3", "Witcher" },
				{ "Сталкер", "S.T.A.L.K.E.R.", "Stalker" },
				{ "Танки", "Мир танков", "World of Tanks", "WOT" },
				{ "ПУБГ", "ПАБГ", "PUBG" },
			}),
			G(4, {
				{ "Скайрим", "Skyrim" },
				{ "Герои 3", "Герои меча и магии 3", "Heroes 3", "HOMM3" },
				{ "Террария", "Terraria" },
				{ "Варкрафт 3", "Warcraft 3", "WC3" },
			}),
			G(5, {
				{ "Готика", "Готика 2", "Gothic", "Gothic 2" },
				{ "Халф-Лайф", "Халф-Лайф 2", "Half-Life", "Half-Life 2" },
				{ "Линейдж 2", "Линейка", "Lineage 2", "L2" },
				{ "Космические рейнджеры", "Space Rangers" },
			}),
			G(6, {
				{ "Мор. Утопия", "Мор", "Pathologic" },
				{ "Вангеры", "Vangers" },
				{ "Дальнобойщики 2", "Hard Truck 2" },
			}),
			G(7, {
				{ "Князь", "Konung" },
				{ "Петька и ВИЧ", "Петька", "Red Comrades" },
				{ "Братья Пилоты", "Pilot Brothers" },
			}),
			G(8, {
				{ "Сапёр", "Minesweeper" },
				{ "Косынка", "Solitaire" },
				{ "Змейка", "Snake" },
			}, { min = 5 }),
		},
	},
	---------------------------------------------------------------------------
	{
		id = "cis_food",
		category = "Еда",
		prompt = "Назови популярное блюдо или фастфуд в СНГ",
		hint = "От домашней кухни до стритфуда",
		strict = false,
		groups = {
			G(1, {
				{ "Пельмени", "Pelmeni" },
				{ "Борщ", "Borscht" },
				{ "Шаурма", "Шаверма", "Донер", "Shawarma", "Doner" },
			}),
			G(2, {
				{ "Плов", "Plov", "Pilaf" },
				{ "Оливье", "Olivier" },
				{ "Блины", "Блинчики", "Pancakes" },
				{ "Пицца", "Pizza" },
			}),
			G(3, {
				{ "Манты", "Manty" },
				{ "Хинкали", "Khinkali" },
				{ "Вареники", "Vareniki" },
				{ "Шашлык", "Shashlik", "BBQ" },
			}),
			G(4, {
				{ "Бешбармак", "Beshbarmak" },
				{ "Драники", "Draniki" },
				{ "Окрошка", "Okroshka" },
				{ "Чебурек", "Чебуреки", "Cheburek" },
			}),
			G(5, {
				{ "Солянка", "Solyanka" },
				{ "Самса", "Samsa" },
				{ "Сырники", "Syrniki" },
				{ "Голубцы", "Golubtsy" },
			}),
			G(6, {
				{ "Холодец", "Студень", "Kholodets" },
				{ "Лагман", "Lagman" },
				{ "Шурпа", "Shurpa" },
				{ "Хачапури", "Khachapuri" },
			}),
			G(7, {
				{ "Куырдак", "Каурдак", "Kuurdak" },
				{ "Баурсаки", "Бауырсак", "Baursak" },
				{ "Эчпочмак", "Треугольник", "Echpochmak" },
			}),
			G(8, {
				{ "Тюря", "Tyurya" },
				{ "Чак-чак", "Chak-chak" },
				{ "Строганина", "Stroganina" },
			}),
		},
	},
	---------------------------------------------------------------------------
	{
		id = "wild_animals",
		category = "Животные",
		prompt = "Назови дикое животное",
		hint = "Звери, птицы, морские обитатели",
		strict = false,
		groups = {
			G(1, {
				{ "Лев", "Lion" },
				{ "Тигр", "Tiger" },
				{ "Медведь", "Bear" },
				{ "Волк", "Wolf" },
			}),
			G(2, {
				{ "Лиса", "Fox" },
				{ "Заяц", "Hare" },
				{ "Слон", "Elephant" },
				{ "Жираф", "Giraffe" },
			}),
			G(3, {
				{ "Панда", "Panda" },
				{ "Кенгуру", "Kangaroo" },
				{ "Крокодил", "Crocodile" },
				{ "Акула", "Shark" },
			}),
			G(4, {
				{ "Рысь", "Lynx" },
				{ "Барс", "Снежный барс", "Ирбис", "Snow leopard" },
				{ "Гепард", "Cheetah" },
				{ "Бегемот", "Hippo", "Hippopotamus" },
			}),
			G(5, {
				{ "Росомаха", "Wolverine" },
				{ "Броненосец", "Armadillo" },
				{ "Ленивец", "Sloth" },
				{ "Фламинго", "Flamingo" },
			}),
			G(6, {
				{ "Утконос", "Platypus" },
				{ "Манул", "Pallas cat" },
				{ "Нарвал", "Narwhal" },
				{ "Сайгак", "Saiga" },
			}),
			G(7, {
				{ "Окапи", "Okapi" },
				{ "Тапир", "Tapir" },
				{ "Каракал", "Caracal" },
				{ "Медоед", "Honey badger" },
			}),
			G(8, {
				{ "Трубкозуб", "Aardvark" },
				{ "Панголин", "Pangolin" },
				{ "Китоглав", "Shoebill" },
				{ "Тихоходка", "Tardigrade" },
			}),
		},
	},
	---------------------------------------------------------------------------
	{
		id = "cis_cities",
		category = "География",
		prompt = "Назови город в СНГ",
		hint = "Любая страна бывшего СССР",
		strict = false,
		groups = {
			G(1, {
				{ "Москва", "Moscow" },
				{ "Санкт-Петербург", "Питер", "СПб", "Saint Petersburg", "St Petersburg" },
				{ "Алматы", "Алма-Ата", "Almaty" },
			}),
			G(2, {
				{ "Астана", "Astana" },
				{ "Киев", "Kyiv", "Kiev" },
				{ "Минск", "Minsk" },
				{ "Ташкент", "Tashkent" },
			}),
			G(3, {
				{ "Казань", "Kazan" },
				{ "Новосибирск", "Novosibirsk" },
				{ "Екатеринбург", "Екб", "Yekaterinburg" },
				{ "Баку", "Baku" },
				{ "Тбилиси", "Tbilisi" },
			}),
			G(4, {
				{ "Ереван", "Yerevan" },
				{ "Бишкек", "Bishkek" },
				{ "Сочи", "Sochi" },
				{ "Шымкент", "Shymkent" },
				{ "Одесса", "Odessa" },
			}),
			G(5, {
				{ "Самарканд", "Samarkand" },
				{ "Калининград", "Kaliningrad" },
				{ "Владивосток", "Vladivostok" },
				{ "Караганда", "Karaganda" },
			}),
			G(6, {
				{ "Бухара", "Bukhara" },
				{ "Гродно", "Grodno" },
				{ "Брест", "Brest" },
				{ "Душанбе", "Dushanbe" },
			}),
			G(7, {
				{ "Актау", "Aktau" },
				{ "Туркестан", "Turkestan" },
				{ "Суздаль", "Suzdal" },
				{ "Мурманск", "Murmansk" },
			}),
			G(8, {
				{ "Дербент", "Derbent" },
				{ "Байконур", "Baikonur" },
				{ "Оймякон", "Oymyakon" },
			}),
		},
	},
	---------------------------------------------------------------------------
	{
		id = "movies_series",
		category = "Кино",
		prompt = "Назови культовый фильм или сериал",
		hint = "Мировой или СНГ",
		strict = false,
		groups = {
			G(1, {
				{ "Гарри Поттер", "Harry Potter" },
				{ "Один дома", "Home Alone" },
				{ "Брат", "Брат 2", "Brat" },
			}),
			G(2, {
				{ "Властелин колец", "Lord of the Rings", "LOTR" },
				{ "Во все тяжкие", "Breaking Bad" },
				{ "Шрек", "Shrek" },
				{ "Бригада", "Brigada" },
			}),
			G(3, {
				{ "Интерстеллар", "Interstellar" },
				{ "Матрица", "The Matrix", "Matrix" },
				{ "Кухня", "Kitchen" },
				{ "Игра престолов", "Game of Thrones", "GOT" },
			}),
			G(4, {
				{ "Бойцовский клуб", "Fight Club" },
				{ "Криминальное чтиво", "Pulp Fiction" },
				{ "Слово пацана", "Slovo patsana" },
				{ "Иван Васильевич меняет профессию", "Иван Васильевич" },
			}),
			G(5, {
				{ "Начало", "Inception" },
				{ "Остров проклятых", "Shutter Island" },
				{ "Бумер", "Bumer" },
				{ "Джентльмены удачи", "Gentlemen of Fortune" },
			}),
			G(6, {
				{ "Кин-дза-дза", "Kin-dza-dza" },
				{ "Солярис", "Solaris" },
				{ "Твин Пикс", "Twin Peaks" },
			}),
			G(7, {
				{ "Сталкер", "Stalker" },
				{ "Семнадцать мгновений весны", "17 мгновений весны" },
				{ "Олдбой", "Oldboy" },
			}),
			G(8, {
				{ "Зеркало", "The Mirror" },
				{ "Игла", "Igla" },
				{ "Асса", "Assa" },
			}),
		},
	},
	---------------------------------------------------------------------------
	{
		id = "solar_system",
		category = "Наука",
		prompt = "Назови планету Солнечной системы",
		hint = "8 планет (+ Плутон)",
		strict = true,
		groups = {
			G(1, {
				{ "Земля", "Earth" },
				{ "Марс", "Mars" },
			}),
			G(2, {
				{ "Юпитер", "Jupiter" },
				{ "Сатурн", "Saturn" },
				{ "Венера", "Venus" },
			}),
			G(3, {
				{ "Меркурий", "Mercury" },
			}),
			G(4, {
				{ "Уран", "Uranus" },
				{ "Нептун", "Neptune" },
			}),
			G(6, {
				{ "Плутон", "Pluto" },
			}, { min = 4, max = 7 }),
		},
	},
	---------------------------------------------------------------------------
	{
		id = "tech_brands",
		category = "Технологии",
		prompt = "Назови известный бренд техники или приложение",
		hint = "Смартфоны, соцсети, сервисы",
		strict = false,
		groups = {
			G(1, {
				{ "Эпл", "Айфон", "Apple", "iPhone" },
				{ "Самсунг", "Samsung" },
				{ "Телеграм", "ТГ", "Telegram", "TG" },
			}),
			G(2, {
				{ "Ютуб", "YouTube" },
				{ "ТикТок", "TikTok" },
				{ "Сяоми", "Ксяоми", "Xiaomi" },
				{ "ВКонтакте", "ВК", "VK" },
			}),
			G(3, {
				{ "Дискорд", "Discord" },
				{ "Гугл", "Google" },
				{ "Яндекс", "Yandex" },
				{ "Сони", "Sony" },
			}),
			G(4, {
				{ "Стим", "Steam" },
				{ "Спотифай", "Spotify" },
				{ "Нинтендо", "Nintendo" },
				{ "Каспи", "Kaspi" },
			}),
			G(5, {
				{ "Твич", "Twitch" },
				{ "Асус", "Asus" },
				{ "Леново", "Lenovo" },
				{ "Вайлдберриз", "ВБ", "Wildberries" },
			}),
			G(6, {
				{ "Нокиа", "Nokia" },
				{ "Блэкберри", "BlackBerry" },
				{ "Реддит", "Reddit" },
			}),
			G(7, {
				{ "Винрар", "WinRAR" },
				{ "Аська", "ICQ" },
				{ "Винамп", "Winamp" },
			}),
			G(8, {
				{ "Майспейс", "MySpace" },
				{ "Фидонет", "FidoNet" },
				{ "Скайп", "Skype" },
			}),
		},
	},
}

-- ─────────────────────────────────────────────────────────────────────────────

local QuestionsModule = {}
QuestionsModule.list = list

local byId = {}
local indexCache = {}
for _, q in ipairs(list) do
	assert(not byId[q.id], "Duplicate question id: " .. q.id)
	byId[q.id] = q
end

function QuestionsModule.get(id: string)
	return byId[id]
end

-- Подгрузка дополнительных вопросов с бэкенда (если задан Config.API_BASE_URL)
function QuestionsModule.syncFromRemote()
	if not Config.API_BASE_URL or Config.API_BASE_URL == "" then return end
	local ok, raw = pcall(function()
		return HttpService:GetAsync(Config.API_BASE_URL .. "/api/questions")
	end)
	if not ok or type(raw) ~= "string" then return end

	local decodedOk, remoteList = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if not decodedOk or type(remoteList) ~= "table" then return end

	for _, q in ipairs(remoteList) do
		if type(q) == "table" and type(q.id) == "string" and type(q.prompt) == "string" and type(q.groups) == "table" then
			if byId[q.id] then
				for i, existing in ipairs(list) do
					if existing.id == q.id then
						list[i] = q
						break
					end
				end
			else
				table.insert(list, q)
			end
			byId[q.id] = q
			indexCache[q.id] = nil
		end
	end
end

-- Индекс AnswerMatcher (строится лениво и кешируется)
function QuestionsModule.getIndex(question)
	local idx = indexCache[question.id]
	if not idx then
		idx = AnswerMatcher.buildIndex(question)
		indexCache[question.id] = idx
	end
	return idx
end

local recent: { string } = {}

local function isRecent(id: string): boolean
	for _, r in ipairs(recent) do
		if r == id then return true end
	end
	return false
end

local function remember(id: string, memory: number)
	table.insert(recent, id)
	while #recent > memory do
		table.remove(recent, 1)
	end
end

-- Выбор вопросов на матч: без повторов в матче, по возможности без недавних
function QuestionsModule.pickMatch(count: number, warmupFirst: boolean, memory: number)
	local rng = Random.new()
	local pool, fallback = {}, {}
	for _, q in ipairs(list) do
		if isRecent(q.id) then
			table.insert(fallback, q)
		else
			table.insert(pool, q)
		end
	end
	rng:Shuffle(pool)
	rng:Shuffle(fallback)
	for _, q in ipairs(fallback) do
		table.insert(pool, q)
	end

	local picked = {}
	for _, q in ipairs(pool) do
		if #picked >= count then break end
		table.insert(picked, q)
	end
	for _, q in ipairs(picked) do
		remember(q.id, memory)
	end
	return picked
end

-- Случайные «козырные» ответы (тир 7–8), которые никто не назвал — для экрана «Можно было»
function QuestionsModule.rareExamples(question, excludeIds: { [string]: boolean }, maxCount: number)
	local candidates = {}
	for _, group in ipairs(question.groups) do
		if group.tier >= 7 then
			for _, answer in ipairs(group.answers) do
				local id = AnswerMatcher.key(answer[1])
				if not excludeIds[id] then
					table.insert(candidates, { name = answer[1], tier = math.floor(group.tier) })
				end
			end
		end
	end
	Random.new():Shuffle(candidates)
	local out = {}
	for i = 1, math.min(maxCount, #candidates) do
		out[i] = candidates[i]
	end
	table.sort(out, function(a, b)
		return a.tier < b.tier
	end)
	return out
end

return QuestionsModule
