--!strict
-- MemoryStore: imita um DataStore do Roblox na memória, com JSON de verdade
-- (para pegar dados não serializáveis) e falhas programáveis.

local serde = require("@lune/serde")

local MemoryStore = {}
MemoryStore.__index = MemoryStore

export type Mock = typeof(setmetatable(
	{} :: { data: { [string]: string }, failNext: number, writes: number },
	MemoryStore
))

function MemoryStore.new(): Mock
	return setmetatable({ data = {}, failNext = 0, writes = 0 }, MemoryStore)
end

local function decode(raw: string?): any
	if raw == nil then
		return nil
	end
	return serde.decode("json", raw)
end

function MemoryStore.get(self: Mock, key: string): (boolean, any)
	if self.failNext > 0 then
		self.failNext -= 1
		return false, nil
	end
	return true, decode(self.data[key])
end

function MemoryStore.update(self: Mock, key: string, transform: (any) -> any): (boolean, any)
	if self.failNext > 0 then
		self.failNext -= 1
		return false, nil
	end
	local old = decode(self.data[key])
	local new = transform(old)
	if new == nil then
		return true, nil
	end
	self.data[key] = serde.encode("json", new)
	self.writes += 1
	return true, decode(self.data[key])
end

-- Leitura direta para os testes conferirem o que foi gravado.
function MemoryStore.peek(self: Mock, key: string): any
	return decode(self.data[key])
end

return MemoryStore
