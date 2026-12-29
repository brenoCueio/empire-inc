--!strict
--[[
	LiveOpsService: documento de operação ao vivo (LiveLogic) no DataStore.

	Todos os servidores leem o mesmo documento e atualizam a cópia a cada
	minuto. Só o painel administrativo grava, por UpdateAsync. Cada ambiente
	tem o próprio armazenamento, então nada da TESTE chega à produção.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RobloxDataStore = require(script.Parent.Parent.Adapters.RobloxDataStore)
local Environment = require(ReplicatedStorage.Shared.Config.Environment)
local LiveLogic = require(ReplicatedStorage.Shared.Logic.LiveLogic)
local DataService = require(script.Parent.DataService)

local LiveOpsService = {}

local KEY = "config"
local REFRESH = 60
local REFRESH_FAILED = 300 -- DataStore fora do ar: insiste com calma

local store: RobloxDataStore.Adapter
local doc: any = LiveLogic.normalize(nil)
local loaded = false
local callbacks: { () -> () } = {}

local function adopt(new: any)
	doc = LiveLogic.normalize(new)
	loaded = true
	for _, callback in callbacks do
		task.spawn(callback)
	end
end

function LiveOpsService.doc(): any
	return doc
end

-- false enquanto nenhuma leitura deu certo neste servidor.
function LiveOpsService.isLoaded(): boolean
	return loaded
end

function LiveOpsService.onChanged(callback: () -> ())
	table.insert(callbacks, callback)
end

function LiveOpsService.store(): RobloxDataStore.Adapter
	return store
end

function LiveOpsService.refresh(): boolean
	local ok, data = store:get(KEY)
	if ok then
		adopt(data)
	end
	return ok
end

-- Muda o documento de forma atômica e usa o resultado na hora aqui; os
-- outros servidores veem em até um minuto.
function LiveOpsService.update(change: (doc: any) -> ()): boolean
	local ok, data = store:update(KEY, function(old: any)
		local new = LiveLogic.normalize(old)
		change(new)
		return new
	end)
	if ok then
		adopt(data)
	end
	return ok
end

-- Contador geral (total de resgates de um código). Com `max`, só soma se
-- couber. "full" = acabou; "error" = não deu para confirmar.
function LiveOpsService.count(key: string, delta: number, max: number?): "ok" | "full" | "error"
	local full = false
	local ok = store:update(key, function(old: any)
		local n = if type(old) == "table" and type(old.n) == "number" then old.n else 0
		full = max ~= nil and delta > 0 and n + delta > max
		if full then
			return nil
		end
		return { n = math.max(0, n + delta) }
	end)
	if full then
		return "full"
	end
	return if ok then "ok" else "error"
end

function LiveOpsService.init() end

function LiveOpsService.start()
	store = RobloxDataStore.new(Environment.storeName(DataService.environment, "LiveOps_v1"))
	while true do
		task.wait(if LiveOpsService.refresh() then REFRESH else REFRESH_FAILED)
	end
end

return LiveOpsService
