--!strict
--[[
	TutorialLogic: os primeiros 30 minutos (cap. 4 do prompt mestre).

	Cada passo tem uma condição lida do perfil. O tutorial reconhece o que o
	jogador já fez: ao conferir, pula todos os passos cujas condições já
	valem (quem construiu antes da missão não precisa repetir). Pular põe o
	passo em "done" com skipped = true; retomar volta ao primeiro passo
	ainda não cumprido.

	Módulo PURO: recebe o perfil e a configuração da loja, não mexe em nada
	além de profile.tutorial.
]]

local TutorialLogic = {}

local function count(t: any): number
	local n = 0
	for _ in t or {} do
		n += 1
	end
	return n
end

local function layoutHas(profile: any, set: any): boolean
	if not set then
		return false
	end
	for _, entry in (profile.estate and profile.estate.layout) or {} do
		if type(entry) == "table" and set[entry.i] then
			return true
		end
	end
	return false
end

-- Condição de cada passo (welcome é só "OK"; done não tem condição).
function TutorialLogic.met(step: string, profile: any, store: any): boolean
	local shop = profile.shop or {}
	local stats = shop.stats or {}
	if step == "build" then
		return count(profile.estate and profile.estate.layout) > 0
	elseif step == "brand" then
		return profile.brand ~= nil
	elseif step == "counter" then
		return layoutHas(profile, store.CHECKOUTS)
	elseif step == "display" then
		return layoutHas(profile, store.DISPLAYS)
	elseif step == "order" then
		local pending = 0
		for _, n in shop.stock or {} do
			pending += n
		end
		for _, n in shop.dock or {} do
			pending += n
		end
		for _, n in shop.cargo or {} do
			pending += n
		end
		return (shop.lotSeq or 0) > 0
			or pending > 0
			or count(shop.deliveries) > 0
			or (profile.supply ~= nil and (profile.supply.no or 0) > 0)
	elseif step == "stock" then
		for _, s in shop.shelves or {} do
			if type(s) == "table" and (s.u or 0) > 0 then
				return true
			end
		end
		return (stats.units or 0) > 0
	elseif step == "open" then
		return shop.open == true or (stats.customers or 0) > 0
	elseif step == "sale" then
		return (stats.sales or 0) > 0
	elseif step == "hire" then
		for _, n in shop.staff or {} do
			if n > 0 then
				return true
			end
		end
		return false
	end
	return false
end

-- Avança enquanto o passo atual já estiver cumprido. Devolve true se mudou.
function TutorialLogic.advance(profile: any, steps: { string }, store: any): boolean
	local tut = profile.tutorial
	local changed = false
	while true do
		local index = table.find(steps, tut.step)
		if not index or tut.step == "done" or tut.step == "welcome" then
			return changed
		end
		if not TutorialLogic.met(tut.step, profile, store) then
			return changed
		end
		tut.step = steps[index + 1] or "done"
		changed = true
	end
end

function TutorialLogic.skip(profile: any): boolean
	local tut = profile.tutorial
	if tut.step == "done" then
		return false
	end
	tut.step = "done"
	tut.skipped = true
	return true
end

-- Volta ao primeiro passo não cumprido (depois de welcome).
function TutorialLogic.resume(profile: any, steps: { string }, store: any): boolean
	local tut = profile.tutorial
	for _, step in steps do
		if step ~= "welcome" and step ~= "done" and not TutorialLogic.met(step, profile, store) then
			tut.step = step
			tut.skipped = nil
			return true
		end
	end
	return false
end

-- Posição para o cartão ("passo 3 de 9"), sem contar welcome e done.
function TutorialLogic.position(step: string, steps: { string }): (number, number)
	local total, at = 0, 0
	for _, s in steps do
		if s ~= "welcome" and s ~= "done" then
			total += 1
			if s == step then
				at = total
			end
		end
	end
	return at, total
end

return TutorialLogic
