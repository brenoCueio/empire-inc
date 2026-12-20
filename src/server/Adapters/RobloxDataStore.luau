--!strict
--[[
	RobloxDataStore: adapta um DataStore do Roblox para a interface Store usada
	pelos módulos puros (ProfileSession, ReceiptProcessor).

	Toda chamada passa por pcall com novas tentativas e espera crescente
	(1 s, 2 s, 4 s... até 16 s). ok = false significa "a chamada falhou",
	nunca "não existe dado".
]]

local DataStoreService = game:GetService("DataStoreService")

local RobloxDataStore = {}
RobloxDataStore.__index = RobloxDataStore

local MAX_ATTEMPTS = 5

export type Adapter = typeof(setmetatable(
	{} :: { _store: DataStore, _name: string },
	RobloxDataStore
))

local function withRetry(label: string, fn: () -> any): (boolean, any)
	local delaySeconds = 1
	for attempt = 1, MAX_ATTEMPTS do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		warn(`[DataStore] {label} falhou (tentativa {attempt}/{MAX_ATTEMPTS}): {result}`)
		if attempt < MAX_ATTEMPTS then
			task.wait(delaySeconds)
			delaySeconds = math.min(delaySeconds * 2, 16)
		end
	end
	return false, nil
end

function RobloxDataStore.new(name: string): Adapter
	return setmetatable(
		{ _store = DataStoreService:GetDataStore(name), _name = name },
		RobloxDataStore
	)
end

function RobloxDataStore.get(self: Adapter, key: string): (boolean, any)
	return withRetry(`{self._name}:get({key})`, function()
		return (self._store:GetAsync(key))
	end)
end

function RobloxDataStore.update(
	self: Adapter,
	key: string,
	transform: (old: any) -> any
): (boolean, any)
	return withRetry(`{self._name}:update({key})`, function()
		-- UpdateAsync é atômico por chave. A transformação não pode esperar (yield).
		return (self._store:UpdateAsync(key, function(old: any)
			return transform(old)
		end))
	end)
end

return RobloxDataStore
