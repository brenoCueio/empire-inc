--!strict
--[[
	EstateLogic: regras puras do território (parcelas e andares).

	Território salvo no perfil (profile.estate):
	  parcels     = { ["px,pz"] = true }   parcelas liberadas
	  cashBought  = quantas parcelas já foram compradas com $
	  floors      = andares liberados em ordem (1 = só o térreo)
	  premiumFloors = true quando o Game Pass de andares foi entregue
	  passes      = { [passKey] = true }  passes já entregues (para não repetir)
	  layout, seq = construções (ver BuildLogic)

	A configuração (Shared.Config.Estate) chega por parâmetro `E`.
	Módulo PURO (testado com Lune).
]]

local EstateLogic = {}

export type ParcelState = "owned" | "available" | "blocked" | "premium" | "maxed"

export type BuyError =
	"bad_parcel"
	| "owned"
	| "premium_only"
	| "not_adjacent"
	| "no_price"
	| "insufficient_funds"
	| "max_floors"

local function isInt(v: any): boolean
	return type(v) == "number" and v == v and math.floor(v) == v
end

function EstateLogic.key(px: number, pz: number): string
	return `{px},{pz}`
end

function EstateLogic.new(E: any): any
	return {
		parcels = { [EstateLogic.key(E.START_PX, E.START_PZ)] = true },
		cashBought = 0,
		floors = E.FREE_FLOORS,
		premiumFloors = false,
		passes = {},
		layout = {},
		seq = 0,
	}
end

function EstateLogic.inBounds(px: any, pz: any, E: any): boolean
	return isInt(px) and isInt(pz) and px >= 0 and pz >= 0 and px < E.PARCELS and pz < E.PARCELS
end

local TIER_BY_LETTER = { S = "free", C = "cash", P = "premium" }

function EstateLogic.tierOf(px: number, pz: number, E: any): string
	local row = E.TIER_MAP[pz + 1]
	local letter = row and string.sub(row, px + 1, px + 1)
	return TIER_BY_LETTER[letter or ""] or "premium"
end

function EstateLogic.owns(estate: any, px: number, pz: number): boolean
	return estate.parcels[EstateLogic.key(px, pz)] == true
end

function EstateLogic.parcelOfCell(x: number, z: number, E: any): (number, number)
	return x // E.PARCEL_CELLS, z // E.PARCEL_CELLS
end

function EstateLogic.ownsCell(estate: any, x: number, z: number, E: any): boolean
	local px, pz = EstateLogic.parcelOfCell(x, z, E)
	return EstateLogic.owns(estate, px, pz)
end

local NEIGHBORS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

function EstateLogic.touchesOwned(estate: any, px: number, pz: number): boolean
	for _, n in NEIGHBORS do
		if EstateLogic.owns(estate, px + n[1], pz + n[2]) then
			return true
		end
	end
	return false
end

function EstateLogic.nextParcelPrice(estate: any, E: any): number?
	return E.CASH_PARCEL_PRICES[estate.cashBought + 1]
end

function EstateLogic.validateBuyParcel(
	estate: any,
	px: any,
	pz: any,
	cash: number,
	E: any
): (boolean, BuyError?, number?)
	if not EstateLogic.inBounds(px, pz, E) then
		return false, "bad_parcel", nil
	end
	if EstateLogic.owns(estate, px, pz) then
		return false, "owned", nil
	end
	if EstateLogic.tierOf(px, pz, E) ~= "cash" then
		return false, "premium_only", nil
	end
	if E.REQUIRE_ADJACENT and not EstateLogic.touchesOwned(estate, px, pz) then
		return false, "not_adjacent", nil
	end
	local price = EstateLogic.nextParcelPrice(estate, E)
	if not price then
		return false, "no_price", nil
	end
	if cash < price then
		return false, "insufficient_funds", price
	end
	return true, nil, price
end

function EstateLogic.buyParcel(estate: any, px: number, pz: number)
	estate.parcels[EstateLogic.key(px, pz)] = true
	estate.cashBought += 1
end

-- Estado de cada parcela, para o visual (dono vê disponível/bloqueada/premium).
function EstateLogic.parcelState(estate: any, px: number, pz: number, E: any): ParcelState
	if EstateLogic.owns(estate, px, pz) then
		return "owned"
	end
	local tier = EstateLogic.tierOf(px, pz, E)
	if tier == "premium" then
		return "premium"
	end
	if not EstateLogic.nextParcelPrice(estate, E) then
		return "maxed"
	end
	if E.REQUIRE_ADJACENT and not EstateLogic.touchesOwned(estate, px, pz) then
		return "blocked"
	end
	return "available"
end

-- Área de `count` parcelas: lado de cada uma e total, em studs.
function EstateLogic.area(count: number, E: any): (number, number)
	local side = E.PARCEL_CELLS * E.CELL
	return side, count * side * side
end

-- Quantos andares já podem ser usados.
function EstateLogic.floorCount(estate: any, E: any): number
	return EstateLogic.topFloor(estate, E) + 1
end

-- Entrega as parcelas de um Game Pass de expansão. Devolve quantas eram novas.
function EstateLogic.grantPremiumParcels(estate: any, passKey: string, E: any): number
	local list = E.PREMIUM_PARCEL_PASSES[passKey]
	if not list then
		return 0
	end
	local added = 0
	for _, key in list do
		if not estate.parcels[key] then
			estate.parcels[key] = true
			added += 1
		end
	end
	estate.passes[passKey] = true
	return added
end

function EstateLogic.grantPremiumFloors(estate: any)
	estate.premiumFloors = true
	estate.passes.skyscraper = true
end

-- Andares que podem ser usados agora (índice f: 0 = térreo).
function EstateLogic.floorAllowed(estate: any, f: any, E: any): boolean
	if not isInt(f) or f >= E.MAX_FLOORS then
		return false
	end
	if f < 0 then
		-- Subsolo: -1 é o primeiro. Desligado enquanto E.BASEMENT_FLOORS é 0.
		return -f <= math.min(estate.basements or 0, E.BASEMENT_FLOORS)
	end
	local number = f + 1
	if number >= E.PREMIUM_FLOOR_FROM then
		return estate.premiumFloors == true
	end
	return number <= estate.floors
end

-- Maior índice de andar liberado (para elevador e seletor de andar).
function EstateLogic.topFloor(estate: any, E: any): number
	local top = 0
	for f = 0, E.MAX_FLOORS - 1 do
		if EstateLogic.floorAllowed(estate, f, E) then
			top = f
		end
	end
	return top
end

-- Próximo andar comprável com $ (número 1-based) e preço.
function EstateLogic.validateBuyFloor(
	estate: any,
	cash: number,
	E: any
): (boolean, BuyError?, number?, number?)
	local number = estate.floors + 1
	if number > E.MAX_FLOORS then
		return false, "max_floors", nil, nil
	end
	if number >= E.PREMIUM_FLOOR_FROM then
		return false, "premium_only", nil, number
	end
	local price = E.FLOOR_PRICES[number]
	if not price then
		return false, "no_price", nil, number
	end
	if cash < price then
		return false, "insufficient_funds", price, number
	end
	return true, nil, price, number
end

function EstateLogic.buyFloor(estate: any)
	estate.floors += 1
end

return EstateLogic
