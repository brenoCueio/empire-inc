--!strict
--[[
	MissionLogic: objetivos opcionais de Bônus e Conquistas. Módulo PURO.

	profile.missions = {
		index = primeira posição da lista ainda não concluída,
		done = { [id] = true }?,  -- concluídos e já pagos
		track = id?,              -- o que o jogador escolheu ver na tela
	}
	`done` e `track` são chaves opcionais: perfil antigo só tem `index`, e tudo
	antes dele já foi pago. O índice continua certo para uma versão anterior do
	jogo não pagar de novo. Cada métrica é calculada do perfil.
]]

local SpotLogic = if script ~= nil
	then require(script.Parent.SpotLogic)
	else (require :: any)("./SpotLogic")
local Store = if script ~= nil
	then require(script.Parent.Parent.Config.Store)
	else (require :: any)("../Config/Store")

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
	elseif metric == "brand" then
		return if profile.brand then 1 else 0
	elseif metric == "campaigns" then
		return shop.campaignSeq or 0
	elseif metric == "staff" then
		local n = 0
		for _, count in shop.staff or {} do
			n += count
		end
		return n
	elseif metric == "contracts" then
		local n = 0
		for _ in shop.contracts or {} do
			n += 1
		end
		return math.max(n, shop.contractSeq or 0)
	elseif metric == "segments" then
		local n = 0
		for _, b in profile.businesses do
			if b.revenue > 0 then
				n += 1
			end
		end
		return n
	elseif metric == "profit" then
		local total = 0
		for _, b in profile.businesses do
			total += b.revenue - b.expenses
		end
		return math.max(0, total)
	elseif metric == "fleet" then
		local n = 0
		for _ in (shop.fleet and shop.fleet.owned) or { pickup = true } do
			n += 1
		end
		return n
	elseif metric == "items" then
		local n = 0
		for _ in (profile.estate and profile.estate.layout) or {} do
			n += 1
		end
		return n
	elseif metric == "spots" then
		return SpotLogic.installed((profile.estate and profile.estate.layout) or {})
	elseif metric == "floors" then
		return (profile.estate and profile.estate.floors) or 1
	elseif metric == "mall" then
		local n = 0
		for _, entry in (profile.estate and profile.estate.layout) or {} do
			if Store.MALL_UNITS[entry.i] and not Store.OFFICE_UNITS[entry.i] then
				n += 1
			end
		end
		return n
	end
	return 0
end

function MissionLogic.get(missions: any, id: any): any?
	for _, m in missions.LIST do
		if m.id == id then
			return m
		end
	end
	return nil
end

-- Concluídos, já contando o que um perfil antigo guardou só pela posição.
function MissionLogic.done(profile: any, missions: any): { [string]: boolean }
	local own = profile.missions
	local done = own.done
	if type(done) ~= "table" then
		done = {}
		own.done = done
	end
	for n = 1, math.min(own.index - 1, #missions.LIST) do
		done[missions.LIST[n].id] = true
	end
	return done
end

-- Marca tudo o que já foi alcançado e devolve só os novos (o servidor paga
-- cada um com id estável, então nada paga duas vezes).
function MissionLogic.advance(profile: any, missions: any, businessId: string): { any }
	local own = profile.missions
	local done = MissionLogic.done(profile, missions)
	local new = {}
	for _, m in missions.LIST do
		if not done[m.id] and MissionLogic.measure(profile, m.metric, businessId) >= m.target then
			done[m.id] = true
			table.insert(new, m)
			if own.track == m.id then
				own.track = nil
			end
		end
	end
	while missions.LIST[own.index] and done[missions.LIST[own.index].id] do
		own.index += 1
	end
	return new
end

-- Escolhe o objetivo que aparece na tela (nil ou "" tira). Devolve se mudou.
function MissionLogic.track(profile: any, missions: any, id: string?): boolean
	local own = profile.missions
	local want = if id == "" then nil else id
	if want == own.track then
		return false
	end
	if
		want
		and (not MissionLogic.get(missions, want) or MissionLogic.done(profile, missions)[want])
	then
		return false
	end
	own.track = want
	return true
end

-- Objetivo acompanhado e progresso (nil quando o jogador não escolheu nenhum).
function MissionLogic.tracked(profile: any, missions: any, businessId: string): (any?, number)
	local m = MissionLogic.get(missions, profile.missions.track)
	if not m or MissionLogic.done(profile, missions)[m.id] then
		return nil, 0
	end
	return m, math.min(MissionLogic.measure(profile, m.metric, businessId), m.target)
end

-- Tudo para o painel: progresso de cada objetivo, na ordem da lista.
function MissionLogic.view(profile: any, missions: any, businessId: string): { any }
	local done = MissionLogic.done(profile, missions)
	local out = {}
	for _, m in missions.LIST do
		table.insert(out, {
			id = m.id,
			got = done[m.id] == true,
			n = if done[m.id]
				then m.target
				else math.min(MissionLogic.measure(profile, m.metric, businessId), m.target),
		})
	end
	return out
end

return MissionLogic
