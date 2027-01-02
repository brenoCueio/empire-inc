--!strict
--[[
	DemoEquip: vitrine dos equipamentos da leva 3 (concessionária, oficina, hotel
	e escritório) no Modo de teste, roteiro 0sm. Quatro fileiras de frente para o
	fundo do terreno (+Z), com corredor para a câmera. Só DEV/TESTE. Módulo PURO.

	Coordenadas locais do território (célula de 4 studs). Parcelas 2,0 e 2,1.
]]

-- No Roblox, pelo script; no Lune (testes), pelo caminho relativo.
local DemoBrands = if script ~= nil
	then require(script.Parent.DemoBrands)
	else (require :: any)("./DemoBrands")

local DemoEquip = {}

DemoEquip.PARCELS = DemoBrands.PARCELS
DemoEquip.FLOORS = 1
DemoEquip.GOODS = table.freeze({
	["49,10"] = { "part_tire", "part_battery" },
} :: { [string]: { string } })

-- Carro à venda em cada vaga (DealerLogic.MODELS).
DemoEquip.CARS = table.freeze({
	car_showcase_premium = "sedan",
	car_showcase_lot = "pickup",
} :: { [string]: string })
-- Peças que os dois boxes gastam (Config/Products).
DemoEquip.PARTS =
	{ "part_oil", "part_oil_filter", "part_brake_pads", "part_tire", "part_battery", "part_wiper" }
DemoEquip.STAFF = { "cashier", "seller", "mechanic", "receptionist", "cleaner" }

-- peça, x, z, largura em células, distância e altura da câmera
local PIECES: { { any } } = {
	{ "car_showcase_premium", 41, 3, 2, 17, 7 },
	{ "car_showcase_lot", 45, 3, 2, 17, 7 },
	{ "dealer_desk", 49, 3, 2, 13, 6 },
	{ "car_color_wall", 52, 3, 2, 11, 5 },
	{ "service_bay_scissor", 41, 10, 2, 17, 7 },
	{ "service_bay_wash", 45, 10, 2, 17, 7 },
	{ "parts_shelf", 49, 10, 2, 10, 5 },
	{ "mechanic_bench", 52, 10, 2, 10, 5 },
	{ "tire_balancer", 55, 10, 1, 9, 5 },
	{ "car_scanner", 57, 10, 1, 9, 5 },
	{ "hotel_room_single_wood", 41, 17, 2, 16, 8 },
	{ "hotel_room_double_modern", 45, 17, 3, 17, 8 },
	{ "hotel_suite_royal", 49, 17, 4, 20, 9 },
	{ "hotel_reception", 54, 17, 3, 12, 6 },
	{ "housekeeping_cart", 58, 17, 1, 9, 5 },
	{ "office_room", 41, 26, 3, 19, 7 },
	{ "office_booth", 45, 26, 2, 15, 6 },
	{ "office_workstation", 48, 26, 2, 12, 6 },
	{ "meeting_table", 51, 26, 3, 13, 6 },
	{ "executive_desk", 55, 26, 2, 12, 6 },
	{ "server_rack", 58, 26, 1, 10, 5 },
}

local spots: { any } = {}
for _, p in PIECES do
	table.insert(spots, { key = p[1], x = p[2], z = p[3], dist = p[5], up = p[6], at = 3 })
end
DemoEquip.SPOTS = table.freeze(spots)

function DemoEquip.entries(): { any }
	local list = DemoBrands.shell()
	for _, p in PIECES do
		table.insert(list, { i = p[1], x = p[2], z = p[3], f = 0, r = 0 })
	end
	-- Caixa para vender as autopeças, fora da vista das câmeras.
	table.insert(list, { i = "checkout", x = 56, z = 3, f = 0, r = 0 })
	return list
end

return table.freeze(DemoEquip)
