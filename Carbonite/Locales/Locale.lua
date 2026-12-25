Nx = Nx or {}
local rawL = {}
Nx.L = setmetatable({}, {
	__index = function(t, k)
		local v = rawL[k]
		if v ~= nil then
			return v
		end
		return k
	end,
	__newindex = function(t, k, v)
		if v == true then
			if rawL[k] == nil then
				rawL[k] = k
			end
		else
			rawL[k] = v
		end
	end
})
