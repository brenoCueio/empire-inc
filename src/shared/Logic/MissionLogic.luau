--!strict
--[[
	MissionLogic: progresso das missões de introdução (V0.3e). Módulo PURO.

	profile.missions = { index = próxima missão (1..#LIST + 1) }
	Cada métrica é calculada do perfil (nada novo para manter em sincronia).
]]

local MissionLogic = {}

function MissionLogic.measure(profile: any, metric: string, businessId: string): number
	local shop = profile.shop
	if metric == "orders" then
		return shop.lotSeq
	elseif metric == "onDisplay" then
		local n = 0
		for _, s in shop.shelves do
			n += s.u
		end
		return math.max(n, shop.stats.units)
	elseif metric == "customers" then
		return shop.stats.customers
	elseif metric == "sales" then
		return shop.stats.sales
	elseif metric == "units" then
		return shop.stats.units
	elseif metric == "level" then
		return shop.level
	elseif metric == "revenue" then
		local b = profile.businesses[businessId]
		return if b then b.revenue else 0
	elseif metric == "goodRating" then
		return if shop.rating.n >= 20 and shop.rating.avg >= 4.5 then 1 else 0
	end
	return 0
end

-- Missão atual e progresso (nil quando todas foram concluídas).
function MissionLogic.current(profile: any, missions: any, businessId: string): (any?, number)
	local m = missions.LIST[profile.missions.index]
	if not m then
		return nil, 0
	end
	return m, math.min(MissionLogic.measure(profile, m.metric, businessId), m.target)
end

-- Avança enquanto a missão atual estiver completa. Devolve as concluídas
-- (o servidor paga cada recompensa com id estável, então nada paga duas vezes).
function MissionLogic.advance(profile: any, missions: any, businessId: string): { any }
	local done = {}
	while true do
		local m, progress = MissionLogic.current(profile, missions, businessId)
		if not m or progress < m.target then
			break
		end
		table.insert(done, m)
		profile.missions.index += 1
	end
	return done
end

return MissionLogic
