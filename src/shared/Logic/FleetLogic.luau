--!strict
--[[
	FleetLogic: frota de veículos de carga (fila 23), sem Roblox.

	Fica no perfil em shop.fleet = { owned = { [id] = true }, active = id }.
	A picape já vem com o jogo. Comprar só registra a posse DEPOIS do
	pagamento aceito (commit). Trocar de veículo exige que a carga atual
	caiba no novo (a carga é uma só e viaja com o veículo ativo).
]]

local FleetLogic = {}

export type Fleet = { owned: { [string]: boolean }, active: string }
export type FleetError = "unknown" | "owned" | "locked" | "no_funds" | "not_owned" | "cargo"

function FleetLogic.new(): Fleet
	return { owned = { pickup = true }, active = "pickup" }
end

function FleetLogic.active(fleet: Fleet?, vehicles: any): any
	local id = fleet and fleet.active or "pickup"
	return vehicles.get(id) or vehicles.PICKUP
end

-- Pode comprar? Devolve (ok, erro, preço).
function FleetLogic.canBuy(
	fleet: Fleet,
	id: any,
	level: number,
	cash: number,
	vehicles: any
): (boolean, FleetError?, number?)
	local v = vehicles.get(id)
	if not v or not v.price then
		return false, "unknown", nil
	end
	if fleet.owned[v.id] then
		return false, "owned", v.price
	end
	if level < (v.unlockLevel or 1) then
		return false, "locked", v.price
	end
	if cash < v.price then
		return false, "no_funds", v.price
	end
	return true, nil, v.price
end

function FleetLogic.commitBuy(fleet: Fleet, id: string)
	fleet.owned[id] = true
end

function FleetLogic.select(
	fleet: Fleet,
	id: any,
	cargoBoxes: number,
	vehicles: any
): (boolean, FleetError?)
	local v = vehicles.get(id)
	if not v then
		return false, "unknown"
	end
	if not fleet.owned[v.id] then
		return false, "not_owned"
	end
	if cargoBoxes > v.capacity then
		return false, "cargo"
	end
	fleet.active = v.id
	return true, nil
end

function FleetLogic.isValid(fleet: any, vehicles: any): boolean
	if type(fleet) ~= "table" or type(fleet.owned) ~= "table" or type(fleet.active) ~= "string" then
		return false
	end
	for id, v in fleet.owned do
		if type(id) ~= "string" or v ~= true or vehicles.get(id) == nil then
			return false
		end
	end
	return fleet.owned[fleet.active] == true
end

return FleetLogic
