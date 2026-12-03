-- SoundConfig · звуковая палитра
--
-- Вся палитра строится на 2 коротких сэмплах из клиента Roblox (rbxasset://) — они есть всегда,
-- ничего не надо загружать в Creator Hub. Высота тона (PlaybackSpeed) превращает их в
-- аккорды и арпеджио, поэтому все звуки игры звучат как одна «студийная» семья.
--
-- Хотите свои звуки? Замените id в Samples на "rbxassetid://<ID>" — каждый cue подхватит.
-- Если сэмпл не загрузился, Sound автоматически переключится на fallback.

return {
	Samples = {
		ping = { id = "rbxasset://sounds/electronicpingshort.wav" },
		click = { id = "rbxasset://sounds/clickfast.wav", fallback = "ping" },
	},

	-- Громкость общей группы интерфейса
	MasterVolume = 0.6,

	-- Базовая высота «нот» (полутона считаются от неё)
	NoteBase = 0.84,

	Cues = {
		hover = { sample = "click", volume = 0.08, pitch = 1.7, jitter = 0.05, cooldown = 0.06 },
		click = { sample = "click", volume = 0.32, pitch = 1.05, jitter = 0.04 },
		key = { sample = "click", volume = 0.05, pitch = 2.1, jitter = 0.08, cooldown = 0.03 },
		pop = { sample = "ping", volume = 0.2, pitch = 1.9 },
		dismiss = { sample = "click", volume = 0.18, pitch = 0.8 },
		error = { sample = "ping", volume = 0.25, pitch = 0.5 },
		tick = { sample = "click", volume = 0.36, pitch = 0.9 },
		tickUrgent = { sample = "ping", volume = 0.28, pitch = 1.32 },
		timeUp = { sample = "ping", volume = 0.42, pitch = 0.56 },
		countTick = { sample = "click", volume = 0.06, pitch = 1.4, cooldown = 0.035 },
		thump = { sample = "ping", volume = 0.45, pitch = 0.36 },
	},
}
