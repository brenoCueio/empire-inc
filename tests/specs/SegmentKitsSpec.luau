--!strict
-- Equipamentos por peças (Config/SegmentKits): cabem na pegada, mostram a
-- mercadoria dentro do móvel e custam por unidade como os expositores antigos.
local roblox = require("@lune/roblox")
local Catalog = require("../../src/shared/Config/Catalog")
local Estate = require("../../src/shared/Config/Estate")
local GoodsBuild = require("../../src/shared/Build/GoodsBuild")
local GoodsLayout = require("../../src/shared/Logic/GoodsLayout")
local ItemModel = require("../../src/shared/Build/ItemModel")
local Products = require("../../src/shared/Config/Products")
local SegmentKits = require("../../src/shared/Config/SegmentKits")
local Store = require("../../src/shared/Config/Store")

local rbx = {
	Instance = roblox.Instance,
	Vector3 = roblox.Vector3,
	CFrame = roblox.CFrame,
	Color3 = roblox.Color3,
	Enum = roblox.Enum,
}

-- Tipos com a mercadoria desenhada (KINDS do GoodsController).
local GOODS: { [string]: boolean } = { shelf = true, fridge = true, bakery = true }

return function(t: any)
	t.describe("SegmentKits (equipamentos dos negócios)", function()
		t.it("toda peça fica dentro da pegada, acima do piso e abaixo da laje", function()
			for _, kit in SegmentKits.LIST do
				local W, D = kit.w * Estate.CELL / 2, kit.d * Estate.CELL / 2
				for _, p in kit.pieces do
					if p.r == nil then
						local where = `{kit.id}.{p.n}`
						t.truthy(math.abs(p.p[1]) + p.s[1] / 2 <= W + 0.01, `{where}: largura`)
						t.truthy(math.abs(p.p[3]) + p.s[3] / 2 <= D + 0.01, `{where}: fundura`)
						t.truthy(p.p[2] - p.s[2] / 2 >= -0.01, `{where}: abaixo do piso`)
						t.truthy(p.p[2] + p.s[2] / 2 <= Estate.FLOOR_HEIGHT, `{where}: na laje`)
					end
				end
			end
		end)

		t.it("mercadoria tem pelo menos dois níveis e cabe no móvel", function()
			for _, kit in SegmentKits.LIST do
				local display = Store.DISPLAYS[kit.id]
				if display and GOODS[display.kind] then
					local item = Catalog.get(kit.id)
					local model =
						ItemModel.build(rbx, item, Estate.CELL, roblox.CFrame.new(0, 0, 0), {
							floors = Estate.MAX_FLOORS,
							floorHeight = Estate.FLOOR_HEIGHT,
						})
					local levels = GoodsBuild.levels(rbx, model)
					t.truthy(#levels >= 2, `{kit.id}: {#levels} níveis`)
					local slots = GoodsLayout.slots(levels, display.units, display.sections or 1)
					t.eq(#slots, display.units, kit.id)
					for _, slot in slots do
						t.truthy(slot.w >= 0.55, `{kit.id}: unidade com {slot.w} de largura`)
					end
				end
			end
		end)

		t.it("preço por unidade fica perto do expositor antigo do mesmo tipo", function()
			local base = {
				shelf = "shelf",
				fridge = "fridge",
				bakery = "pastry_case",
				kitchen = "stove",
				barista = "coffee_machine",
				rack = "clothes_rack",
				jewel = "jewel_case",
				demo = "demo_table",
			}
			for _, kit in SegmentKits.LIST do
				local display = Store.DISPLAYS[kit.id]
				if display then
					local old = base[display.kind]
					local ref = (Catalog.get(old) :: any).price / Store.DISPLAYS[old].units
					local ratio = kit.price / display.units / ref
					t.truthy(ratio >= 0.95 and ratio <= 1.4, `{kit.id}: {ratio}`)
				end
			end
		end)

		t.it("leva 3: variações de quarto, box e vaga valem como a peça original", function()
			for _, pair in
				{
					{ Store.HOTEL_ROOMS, "hotel_room_single_wood", "hotel_room_single", "Bed" },
					{ Store.HOTEL_ROOMS, "hotel_room_double_modern", "hotel_room_double", "Bed" },
					{ Store.HOTEL_ROOMS, "hotel_suite_royal", "hotel_suite", "Bed" },
					{ Store.WORKSHOP_BAYS, "service_bay_scissor", "service_bay" },
					{ Store.WORKSHOP_BAYS, "service_bay_wash", "service_bay" },
					{ Store.DEALER_SPOTS, "car_showcase_premium", "car_showcase", "Base" },
					{ Store.DEALER_SPOTS, "car_showcase_lot", "car_showcase", "Base" },
				} :: { any }
			do
				local list, id, old, part = pair[1], pair[2], pair[3], pair[4]
				t.eq(list[id], list[old], id)
				t.eq((Catalog.get(id) :: any).price, (Catalog.get(old) :: any).price, id)
				-- Nome de peça que o servidor procura (limpeza do quarto, compra do carro).
				if part then
					local found = false
					for _, p in (Catalog.get(id) :: any).kit or {} do
						found = found or p.n == part
					end
					for _, kit in SegmentKits.LIST do
						if kit.id == id then
							for _, p in kit.pieces do
								found = found or p.n == part
							end
						end
					end
					t.truthy(found, `{id} sem {part}`)
				end
			end
		end)

		t.it("estante de autopeças recebe as peças da oficina", function()
			local n = 0
			for _, p in Products.LIST :: any do
				if p.cat == "autoparts" or p.category == "autoparts" then
					t.eq(p.display, Store.DISPLAYS.parts_shelf.kind, p.id)
					n += 1
				end
			end
			t.truthy(n >= 5, `{n} autopeças`)
		end)

		t.it("fruta e verdura têm a cor do alimento, nunca sorteada", function()
			for _, p in Products.LIST :: any do
				if GoodsLayout.formOf(p) == "fruit" then
					local key = p.family or p.id
					t.truthy(GoodsLayout.FRUIT[key], `{key} sem cor em GoodsLayout.FRUIT`)
				end
			end
		end)
	end)
end
