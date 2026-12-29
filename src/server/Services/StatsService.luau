--!strict
--[[
	StatsService: números diários para o painel administrativo (V50, P4).

	Cada servidor soma na memória e grava de tempos em tempos, num registro
	por dia, por UpdateAsync. Guarda só contagens, nada por jogador. O Modo de
	teste não entra na conta.

	active, new           jogadores do dia e quantos são novos
	d1, d7, d30           voltaram 1, 7 e 30 dias depois do primeiro acesso
	daily, streak, event, code, campaign, admin   resgates por origem
	cash, gems            $ e diamantes distribuídos
	parcels, floors       expansões compradas com $
	buys, robux           compras de verdade na loja premium
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rewards = require(ReplicatedStorage.Shared.Config.Rewards)
local CalendarLogic = require(ReplicatedStorage.Shared.Logic.CalendarLogic)
local LiveOpsService = require(script.Parent.LiveOpsService)

local StatsService = {}

local FLUSH = 120
local TODAY_CACHE = 60
local RETURNS = { [0] = "new", [1] = "d1", [7] = "d7", [30] = "d30" }

local buffer: { [string]: { [string]: number } } = {}
local cache: { [string]: { at: number, data: any } } = {}

local function today(): number
	return CalendarLogic.dayNumber(os.time(), Rewards.UTC_OFFSET_HOURS)
end

local function keyOf(day: number): string
	return CalendarLogic.key(CalendarLogic.toDate(day))
end

function StatsService.add(name: string, n: number)
	local key = keyOf(today())
	local day = buffer[key] or {}
	day[name] = (day[name] or 0) + n
	buffer[key] = day
end

-- Primeiro acesso do jogador no dia.
function StatsService.visit(createdAt: number)
	StatsService.add("active", 1)
	local name = RETURNS[today() - CalendarLogic.dayNumber(createdAt, Rewards.UTC_OFFSET_HOURS)]
	if name then
		StatsService.add(name, 1)
	end
end

function StatsService.granted(source: string, grants: { any })
	StatsService.add(source, 1)
	for _, g in grants do
		if g.kind == "cash" then
			StatsService.add("cash", g.a or 0)
		elseif g.kind == "gems" then
			StatsService.add("gems", g.n or 0)
		end
	end
end

function StatsService.flush()
	local pending = buffer
	buffer = {}
	for key, counts in pending do
		local ok = LiveOpsService.store():update(`stat_{key}`, function(old: any)
			local new = if type(old) == "table" then old else {}
			for name, n in counts do
				new[name] = (new[name] or 0) + n
			end
			return new
		end)
		if not ok then -- volta para a memória e tenta na próxima
			for name, n in counts do
				local day = buffer[key] or {}
				day[name] = (day[name] or 0) + n
				buffer[key] = day
			end
		end
	end
end

-- Últimos `days` dias, do mais antigo ao de hoje. Dia passado fica em cache.
function StatsService.read(days: number): { any }
	local out = {}
	for day = today() - days + 1, today() do
		local key = keyOf(day)
		local c = cache[key]
		if not c or (day >= today() - 1 and os.clock() - c.at > TODAY_CACHE) then
			local ok, data = LiveOpsService.store():get(`stat_{key}`)
			c = { at = os.clock(), data = if ok and type(data) == "table" then data else {} }
			if ok then
				cache[key] = c
			end
		end
		table.insert(out, { date = key, n = c.data })
	end
	return out
end

function StatsService.start()
	game:BindToClose(StatsService.flush)
	while true do
		task.wait(FLUSH)
		StatsService.flush()
	end
end

return StatsService
