-- Sound · клиентский звуковой движок интерфейса
--   Sound.play("click")              — cue из SoundConfig
--   Sound.note(7, 0.3)               — нота (полутоны от NoteBase)
--   Sound.arp({0, 4, 7}, 0.07, 0.25) — арпеджио
--   Sound.tier(8)                    — фирменный «стинг» тира редкости
--   Sound.intro() / Sound.submit() / Sound.board() / Sound.winner()

local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")

local SoundConfig = require(script.Parent:WaitForChild("SoundConfig"))

local Sound = {}

local group: SoundGroup
local templates: { [string]: Sound } = {}
local lastPlayed: { [string]: number } = {}
local rng = Random.new()
local initialized = false
local muted = false

local function semitone(st: number): number
	return SoundConfig.NoteBase * 2 ^ (st / 12)
end

function Sound.init()
	if initialized then return end
	initialized = true

	group = Instance.new("SoundGroup")
	group.Name = "BallKnowledgeUI"
	group.Volume = muted and 0 or SoundConfig.MasterVolume

	-- мягкие верха + короткая «студийная» реверберация
	local eq = Instance.new("EqualizerSoundEffect")
	eq.HighGain = -4
	eq.MidGain = 0
	eq.LowGain = 1.5
	eq.Priority = 1
	eq.Parent = group

	local reverb = Instance.new("ReverbSoundEffect")
	reverb.DecayTime = 0.9
	reverb.Density = 0.8
	reverb.Diffusion = 0.9
	reverb.DryLevel = 0
	reverb.WetLevel = -16
	reverb.Priority = 2
	reverb.Parent = group

	group.Parent = SoundService

	local preload = {}
	for name, def in pairs(SoundConfig.Samples) do
		local s = Instance.new("Sound")
		s.Name = name
		s.SoundId = def.id
		s.Volume = 1
		s.SoundGroup = group
		s.Parent = group
		templates[name] = s
		table.insert(preload, s)
	end

	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(preload, function(assetId, status)
				if status == Enum.AssetFetchStatus.Success then return end
				for name, def in pairs(SoundConfig.Samples) do
					if def.id == assetId and def.fallback and SoundConfig.Samples[def.fallback] then
						templates[name].SoundId = SoundConfig.Samples[def.fallback].id
					end
				end
			end)
		end)
	end)
end

local function spawnSound(sample: string, volume: number, speed: number, delay: number?)
	local tpl = templates[sample]
	if not tpl then return end
	local function go()
		local s = tpl:Clone()
		s.Volume = volume
		s.PlaybackSpeed = speed
		s.Parent = group
		s:Play()
		s.Ended:Once(function()
			s:Destroy()
		end)
		task.delay(4, function()
			if s.Parent then s:Destroy() end
		end)
	end
	if delay and delay > 0 then
		task.delay(delay, go)
	else
		go()
	end
end

function Sound.play(cueName: string, overrides: { volume: number?, pitch: number?, delay: number? }?)
	if not initialized then Sound.init() end
	local cue = SoundConfig.Cues[cueName]
	if not cue then return end
	local t = os.clock()
	if cue.cooldown and lastPlayed[cueName] and t - lastPlayed[cueName] < cue.cooldown then
		return
	end
	lastPlayed[cueName] = t
	local pitch = (overrides and overrides.pitch) or cue.pitch or 1
	if cue.jitter then
		pitch *= 1 + rng:NextNumber(-cue.jitter, cue.jitter)
	end
	spawnSound(cue.sample, (overrides and overrides.volume) or cue.volume, pitch, overrides and overrides.delay)
end

function Sound.note(st: number, volume: number?, delay: number?, sample: string?)
	if not initialized then Sound.init() end
	spawnSound(sample or "ping", volume or 0.25, semitone(st), delay)
end

function Sound.arp(notes: { number }, spacing: number, volume: number?, startDelay: number?)
	for i, st in ipairs(notes) do
		Sound.note(st, volume, (startDelay or 0) + (i - 1) * spacing)
	end
end

-- Фирменные «стинги» ---------------------------------------------------------

-- мажорная лестница: каждый тир звучит выше предыдущего
local TIER_NOTES = { 0, 2, 4, 5, 7, 9, 11, 12 }

function Sound.tier(tier: number)
	if tier <= 0 then
		Sound.play("dismiss")
		return
	end
	local root = TIER_NOTES[math.clamp(tier, 1, 8)]
	if tier <= 3 then
		Sound.note(root, 0.18 + tier * 0.03)
	elseif tier <= 6 then
		Sound.note(root, 0.26)
		Sound.note(root + 4, 0.2, 0.06)
	elseif tier == 7 then
		-- «Сигма»: глубокий минорный аккорд + низкий удар
		Sound.play("thump")
		Sound.arp({ root - 12, root - 9, root - 5, root }, 0.055, 0.26)
	else
		-- «Cooked»: быстрый подъём + искры
		Sound.play("thump")
		Sound.arp({ 0, 4, 7, 12, 16 }, 0.05, 0.28)
		for i = 1, 7 do
			Sound.note(19 + rng:NextInteger(0, 7), 0.16 * (1 - i / 9), 0.28 + i * 0.045)
		end
	end
end

function Sound.intro()
	Sound.arp({ 0, 4, 7 }, 0.075, 0.24)
	Sound.note(12, 0.18, 0.26)
end

function Sound.submit()
	Sound.play("click")
	Sound.note(7, 0.22, 0.02)
	Sound.note(12, 0.22, 0.09)
end

function Sound.board()
	Sound.arp({ 12, 7, 4 }, 0.06, 0.16)
end

function Sound.winner()
	Sound.play("thump")
	Sound.arp({ 0, 4, 7, 12, 16, 19, 24 }, 0.07, 0.26)
	for i = 1, 10 do
		Sound.note(19 + rng:NextInteger(0, 9), 0.14 * (1 - i / 12), 0.5 + i * 0.05)
	end
end

function Sound.isMuted(): boolean
	return muted
end

function Sound.setMuted(value: boolean)
	muted = value == true
	if not initialized then Sound.init() end
	if group then
		group.Volume = muted and 0 or SoundConfig.MasterVolume
	end
end

return Sound
