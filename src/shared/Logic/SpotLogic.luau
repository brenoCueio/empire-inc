--!strict
--[[
	SpotLogic: compra das vagas comerciais.

	O jogador compra o DIREITO permanente a N vagas (estate.spots); a vaga
	física no layout é só onde esse direito está sendo usado. Guardar, mover e
	recolocar não custa nada, e o preço da próxima depende só de quantas já
	foram compradas. Módulo PURO.
]]

local Config = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Config.ParkingSpots)
	else (require :: any)("../Config/ParkingSpots")
local Infra = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Config.Infra)
	else (require :: any)("../Config/Infra")

local SpotLogic = {}

function SpotLogic.isSpot(itemId: string): boolean
	return Infra.SPOTS[itemId] ~= nil
end

-- Preço do n-ésimo desbloqueio (n a partir de 1).
function SpotLogic.price(n: number): number
	local list = Config.PRICES
	if n <= #list then
		return list[math.max(1, n)]
	end
	local raw = math.min(list[#list] * Config.GROWTH ^ (n - #list), Config.MAX_PRICE)
	local unit = 10 ^ math.max(0, math.floor(math.log10(raw) + 1e-9) - 1)
	return math.min(math.floor(raw / unit + 0.5) * unit, Config.MAX_PRICE)
end

function SpotLogic.installed(layout: { [string]: any }): number
	local n = 0
	for _, e in layout do
		if SpotLogic.isSpot(e.i) then
			n += 1
		end
	end
	return n
end

-- Quanto custa pôr mais uma vaga: nada se sobra direito comprado.
function SpotLogic.nextPrice(installed: number, owned: number): number
	if installed < owned then
		return 0
	end
	return SpotLogic.price(installed + 1)
end

-- Preço próprio no BuildLogic (ctx.priceOf); nil = preço do catálogo.
function SpotLogic.priceOf(layout: { [string]: any }, owned: number, itemId: string): number?
	if not SpotLogic.isSpot(itemId) then
		return nil
	end
	return SpotLogic.nextPrice(SpotLogic.installed(layout), owned)
end

-- Clientes simultâneos com `working` vagas FUNCIONANDO (Parking.survey).
function SpotLogic.capacity(working: number): number
	if working <= 0 then
		return Config.BASE_CUSTOMERS
	end
	return math.min(working * Config.CUSTOMERS_PER_SPOT, Config.MAX_CUSTOMERS)
end

return SpotLogic
