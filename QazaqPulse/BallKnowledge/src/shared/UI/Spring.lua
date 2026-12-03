-- Spring · физика пружин в стиле iOS (response + dampingFraction)
-- Поддерживает number, UDim2, UDim, Vector2, Color3. Сам засыпает в покое.
--
--   local s = Spring.new(0, Theme.Spring.Bouncy, function(v) frame.Rotation = v end)
--   s:to(15)          -- плавно к цели
--   s:impulse(-40)    -- «пинок» скоростью (тактильный отклик)
--   s:snap(0)         -- мгновенно

local RunService = game:GetService("RunService")

local Spring = {}
Spring.__index = Spring

local active: { [any]: boolean } = {}
local connection: RBXScriptConnection? = nil
local SUBSTEP = 1 / 240

local function pack(v: any): (string, { number })
	local t = typeof(v)
	if t == "number" then
		return t, { v }
	elseif t == "UDim2" then
		return t, { v.X.Scale, v.X.Offset, v.Y.Scale, v.Y.Offset }
	elseif t == "UDim" then
		return t, { v.Scale, v.Offset }
	elseif t == "Vector2" then
		return t, { v.X, v.Y }
	elseif t == "Color3" then
		return t, { v.R, v.G, v.B }
	end
	error("Spring: unsupported type " .. t)
end

local function unpackValue(kind: string, a: { number }): any
	if kind == "number" then
		return a[1]
	elseif kind == "UDim2" then
		return UDim2.new(a[1], a[2], a[3], a[4])
	elseif kind == "UDim" then
		return UDim.new(a[1], a[2])
	elseif kind == "Vector2" then
		return Vector2.new(a[1], a[2])
	else
		return Color3.new(math.clamp(a[1], 0, 1), math.clamp(a[2], 0, 1), math.clamp(a[3], 0, 1))
	end
end

-- точность покоя по компонентам: offset-пиксели грубее, scale/цвет тоньше
local function epsilons(kind: string, n: number, custom: number?): { number }
	local e = table.create(n, custom or 0.001)
	if kind == "UDim2" and not custom then
		e = { 0.0005, 0.1, 0.0005, 0.1 }
	elseif kind == "UDim" and not custom then
		e = { 0.0005, 0.1 }
	elseif kind == "Vector2" and not custom then
		e = { 0.05, 0.05 }
	end
	return e
end

local function step(dt: number)
	dt = math.min(dt, 1 / 20)
	-- снимок: onUpdate может будить другие пружины, а менять таблицу во время pairs нельзя
	local batch = {}
	for s in pairs(active) do
		table.insert(batch, s)
	end
	for _, s in ipairs(batch) do
		local w = s._omega
		local z = s._damping
		local x, v, t = s._x, s._v, s._t
		local remaining = dt
		while remaining > 1e-6 do
			local h = math.min(SUBSTEP, remaining)
			remaining -= h
			for i = 1, #x do
				local a = -w * w * (x[i] - t[i]) - 2 * z * w * v[i]
				v[i] += a * h
				x[i] += v[i] * h
			end
		end
		local resting = true
		for i = 1, #x do
			if math.abs(x[i] - t[i]) > s._eps[i] or math.abs(v[i]) > s._eps[i] * 8 then
				resting = false
				break
			end
		end
		if resting then
			for i = 1, #x do
				x[i] = t[i]
				v[i] = 0
			end
			active[s] = nil
		end
		if s._onUpdate then
			local ok, err = pcall(s._onUpdate, unpackValue(s._kind, x))
			if not ok then
				warn("[Spring] onUpdate error:", err)
				active[s] = nil
			end
		end
	end
	if next(active) == nil and connection then
		connection:Disconnect()
		connection = nil
	end
end

local function wake(s)
	if s._destroyed then return end
	active[s] = true
	if not connection then
		connection = RunService.RenderStepped:Connect(step)
	end
end

export type Options = { response: number?, damping: number?, epsilon: number? }

function Spring.new(initial: any, options: Options?, onUpdate: ((any) -> ())?)
	local kind, arr = pack(initial)
	local self = setmetatable({}, Spring)
	self._kind = kind
	self._x = arr
	self._v = table.create(#arr, 0)
	self._t = table.clone(arr)
	self._eps = epsilons(kind, #arr, options and options.epsilon)
	self._onUpdate = onUpdate
	self:configure(options)
	if onUpdate then
		onUpdate(initial)
	end
	return self
end

function Spring:configure(options: Options?)
	local response = (options and options.response) or 0.45
	self._omega = 2 * math.pi / math.max(response, 0.01)
	self._damping = (options and options.damping) or 0.82
	return self
end

function Spring:to(target: any)
	local _, arr = pack(target)
	self._t = arr
	wake(self)
	return self
end

function Spring:impulse(velocity: any)
	local _, arr = pack(velocity)
	for i = 1, #arr do
		self._v[i] += arr[i]
	end
	wake(self)
	return self
end

function Spring:snap(value: any)
	local _, arr = pack(value)
	self._x = table.clone(arr)
	self._t = table.clone(arr)
	self._v = table.create(#arr, 0)
	active[self] = nil
	if self._onUpdate then
		self._onUpdate(value)
	end
	return self
end

function Spring:get(): any
	return unpackValue(self._kind, self._x)
end

function Spring:target(): any
	return unpackValue(self._kind, self._t)
end

function Spring:isResting(): boolean
	return active[self] == nil
end

function Spring:destroy()
	self._destroyed = true
	active[self] = nil
	self._onUpdate = nil
end

-- Удобство: пружина, привязанная к свойству инстанса
function Spring.bind(instance: Instance, property: string, options: Options?)
	local s = Spring.new((instance :: any)[property], options, function(v)
		(instance :: any)[property] = v
	end)
	instance.Destroying:Once(function()
		s:destroy()
	end)
	return s
end

return Spring
