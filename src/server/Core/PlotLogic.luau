--!strict
--[[
	PlotLogic: regras de terrenos, sem Roblox (testado com Lune).

	Escritura (deed) = lote que pertence ao jogador e fica salvo no perfil.
	Slot = espaço físico do mapa NESTE servidor. Ao entrar num servidor, cada
	escritura ocupa um slot livre do mesmo tamanho, de preferência no mesmo
	bairro. Assim dois jogadores nunca disputam o mesmo lote entre servidores.
]]

local PlotLogic = {}

export type Slot = {
	id: string,
	district: string,
	size: string,
}

export type Deed = {
	size: string,
	district: string,
	createdAt: number,
	businessId: string?,
}

export type Rules = {
	MAX_DEEDS: number,
	FIRST_LOT_FREE: boolean,
	PRICE: { [string]: number },
}

export type ClaimError = "slot_unknown" | "slot_taken" | "max_deeds" | "insufficient_funds"

function PlotLogic.deedCount(profile: any): number
	local n = 0
	for _ in profile.deeds do
		n += 1
	end
	return n
end

-- Escolhe um slot livre para uma escritura: mesmo tamanho, de preferência no
-- mesmo bairro, sempre na mesma ordem (determinístico).
function PlotLogic.assignSlot(
	slots: { Slot },
	occupied: { [string]: any },
	size: string,
	district: string?
): string?
	local fallback: string? = nil
	for _, slot in slots do
		if slot.size == size and occupied[slot.id] == nil then
			if district == nil or slot.district == district then
				return slot.id
			end
			fallback = fallback or slot.id
		end
	end
	return fallback
end

-- Preço de comprar uma nova escritura do tamanho do slot.
function PlotLogic.priceFor(profile: any, slot: Slot, rules: Rules): number
	if rules.FIRST_LOT_FREE and PlotLogic.deedCount(profile) == 0 then
		return 0
	end
	return rules.PRICE[slot.size] or math.huge
end

-- Confere se o jogador pode comprar este slot. Não altera nada.
function PlotLogic.validateClaim(
	profile: any,
	slot: Slot?,
	occupied: { [string]: any },
	rules: Rules
): (boolean, ClaimError?, number)
	if slot == nil then
		return false, "slot_unknown", 0
	end
	if occupied[slot.id] ~= nil then
		return false, "slot_taken", 0
	end
	if PlotLogic.deedCount(profile) >= rules.MAX_DEEDS then
		return false, "max_deeds", 0
	end
	local price = PlotLogic.priceFor(profile, slot, rules)
	if profile.personal.cash < price then
		return false, "insufficient_funds", price
	end
	return true, nil, price
end

-- Cria a escritura no perfil (depois que o pagamento, se houver, deu certo).
function PlotLogic.createDeed(profile: any, deedId: string, slot: Slot, now: number): Deed
	local deed: Deed = {
		size = slot.size,
		district = slot.district,
		createdAt = now,
		businessId = nil,
	}
	profile.deeds[deedId] = deed
	return deed
end

return PlotLogic
