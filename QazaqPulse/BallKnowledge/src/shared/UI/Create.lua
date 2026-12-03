-- Create · компактный конструктор инстансов
--   Create("Frame", { Size = ..., Parent = ..., Create("UICorner", {...}) })
-- Строковые ключи → свойства, элементы массива → дочерние инстансы.

return function(className: string, props: { [any]: any }?): any
	local inst = Instance.new(className)
	local parent = nil
	if props then
		for k, v in pairs(props) do
			if type(k) == "number" then
				continue
			elseif k == "Parent" then
				parent = v
			else
				(inst :: any)[k] = v
			end
		end
		for _, child in ipairs(props) do
			child.Parent = inst
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end
