Nx = Nx or {}
local rawQL = {}
Nx.QL = setmetatable({}, {
	__index = function(t, k)
		local v = rawQL[k]
		if v ~= nil then
			return v
		end
		return k
	end,
	__newindex = function(t, k, v)
		if v == true then
			if rawQL[k] == nil then
				rawQL[k] = k
			end
		else
			rawQL[k] = v
		end
	end
})


