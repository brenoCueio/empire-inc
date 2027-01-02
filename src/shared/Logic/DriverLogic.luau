--!strict
--[[
	DriverLogic: motoristas da frota (fila 23), puro.

	O jogador contrata um motorista para um veículo da frota que não esteja
	usando (o ativo é o que ele mesmo chama). O motorista repete uma rota:
	vai ao centro de distribuição, compra N caixas de um produto pelo preço
	de tabela (sem os +15% da entrega do fornecedor), volta e descarrega na
	doca. Cada viagem vira um lote em shop.deliveries com d = veículo, então
	a chegada usa o mesmo caminho dos pedidos (uma entrega só, salva).

	shop.drivers = { [vehicleId] = { p = produto, b = caixas, on = bool } }
	Salário por motorista: Vehicles.DRIVER.salary por minuto.
]]

local DriverLogic = {}

export type Driver = { p: string, b: number, on: boolean }
export type DriverError = "not_owned" | "active" | "unknown_product" | "locked" | "boxes" | "none"

-- Tempo de uma viagem (ida e volta + carga), em segundos inteiros.
function DriverLogic.tripSeconds(vehicle: any, driver: any): number
	return math.floor(driver.routeStuds / vehicle.maxSpeed + driver.loadSeconds + 0.5)
end

function DriverLogic.validate(
	shop: any,
	vehicleId: any,
	productId: any,
	boxes: any,
	level: number,
	vehicles: any,
	products: any
): (boolean, DriverError?)
	local fleet = shop.fleet or { owned = { pickup = true }, active = "pickup" }
	local v = vehicles.get(vehicleId)
	if not v or not fleet.owned[v.id] then
		return false, "not_owned"
	end
	if fleet.active == v.id then
		return false, "active"
	end
	local product = type(productId) == "string" and products.get(productId) or nil
	if not product or product.recipe ~= nil or product.kit ~= nil then
		return false, "unknown_product"
	end
	if level < (product.unlockLevel or 1) then
		return false, "locked"
	end
	if type(boxes) ~= "number" or boxes ~= math.floor(boxes) or boxes < 1 or boxes > v.capacity then
		return false, "boxes"
	end
	return true, nil
end

-- Viagem em andamento deste veículo? (lote com d = veículo)
function DriverLogic.onTrip(shop: any, vehicleId: string): boolean
	for _, d in shop.deliveries or {} do
		if d.d == vehicleId then
			return true
		end
	end
	return false
end

-- Maior veículo livre da frota para um motorista: comprado, fora de uso pelo
-- jogador, sem rota fixa e sem viagem em andamento.
function DriverLogic.freeVehicle(shop: any, fleet: any, vehicles: any): any?
	local best: any = nil
	for _, v in vehicles.FLEET do
		if
			fleet.owned[v.id]
			and fleet.active ~= v.id
			and not (shop.drivers and shop.drivers[v.id])
			and not DriverLogic.onTrip(shop, v.id)
			and (best == nil or v.capacity > best.capacity)
		then
			best = v
		end
	end
	return best
end

-- Motoristas prontos para sair (ligados e sem viagem), em ordem de id.
function DriverLogic.ready(shop: any): { string }
	local out = {}
	for id, drv in shop.drivers or {} do
		if drv.on and not DriverLogic.onTrip(shop, id) then
			table.insert(out, id)
		end
	end
	table.sort(out)
	return out
end

function DriverLogic.count(shop: any): number
	local n = 0
	for _ in shop.drivers or {} do
		n += 1
	end
	return n
end

function DriverLogic.isValid(drivers: any, vehicles: any): boolean
	if drivers == nil then
		return true
	end
	if type(drivers) ~= "table" then
		return false
	end
	for id, drv in drivers do
		if
			type(id) ~= "string"
			or not vehicles.get(id)
			or type(drv) ~= "table"
			or type(drv.p) ~= "string"
			or type(drv.b) ~= "number"
			or drv.b < 1
			or drv.b ~= math.floor(drv.b)
			or type(drv.on) ~= "boolean"
		then
			return false
		end
	end
	return true
end

return DriverLogic
