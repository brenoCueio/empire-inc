--!strict
--[[
	PremiumLogic: regras puras da loja premium.
	profile.store = { hist = { { id, o = oferta, a = valor, r = Robux, t, s = simulada } } },
	do mais antigo ao mais novo. O registro permanente das compras é o
	PurchaseLedger; este histórico é o que o jogador vê.
]]

local Premium = if script ~= nil
	then require(script.Parent.Parent.Config.Premium)
	else (require :: any)("../Config/Premium")

local SpotLogic = if script ~= nil
	then require(script.Parent.SpotLogic)
	else (require :: any)("./SpotLogic")

local PremiumLogic = {}

export type Mode = "off" | "sim" | "live"
export type Entry = { id: string, o: string, a: number, r: number, t: number, s: boolean }

-- Compra de verdade só com a chave ligada, só na produção e nunca no Modo de
-- teste. Simulação só fora da produção e só no Modo de teste (perfil que não
-- é salvo).
function PremiumLogic.mode(env: string, sandbox: boolean, real: boolean): Mode
	if env ~= "prod" and sandbox then
		return "sim"
	end
	return if real and env == "prod" and not sandbox then "live" else "off"
end

-- Vagas do jogador: as compradas para sempre ou, no Modo de teste (que monta
-- lojas prontas sem comprar), as construídas.
function PremiumLogic.spots(estate: any): number
	return math.max(estate.spots or 0, SpotLogic.installed(estate.layout))
end

-- Por que esta oferta não pode ser comprada agora (nil = pode).
function PremiumLogic.blocked(offer: any, profile: any, mode: Mode, maxBalance: number): string?
	if not offer.ready then
		return "soon"
	end
	if offer.pass and profile.estate.passes[offer.pass] then
		return "owned"
	end
	if mode == "off" or (mode == "live" and offer.robloxId == 0) then
		return "off"
	end
	if offer.minSpots and PremiumLogic.spots(profile.estate) < offer.minSpots then
		return "spots"
	end
	if offer.amount and profile.personal.cash + offer.amount > maxBalance then
		return "balance_cap"
	end
	return nil
end

function PremiumLogic.record(profile: any, entry: Entry)
	profile.store = profile.store or { hist = {} }
	local hist = profile.store.hist
	for _, e in hist do
		if e.id == entry.id then
			return
		end
	end
	table.insert(hist, entry)
	while #hist > Premium.HISTORY_MAX do
		table.remove(hist, 1)
	end
end

function PremiumLogic.isValid(store: any): boolean
	if type(store) ~= "table" or type(store.hist) ~= "table" then
		return false
	end
	if #store.hist > Premium.HISTORY_MAX then
		return false
	end
	for _, e in store.hist do
		if
			type(e) ~= "table"
			or type(e.id) ~= "string"
			or type(e.o) ~= "string"
			or type(e.a) ~= "number"
			or type(e.r) ~= "number"
			or type(e.t) ~= "number"
			or type(e.s) ~= "boolean"
		then
			return false
		end
	end
	return true
end

return PremiumLogic
