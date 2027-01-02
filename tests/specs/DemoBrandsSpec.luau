-- Vitrine das marcas do Modo de teste (Config/DemoBrands).
local Catalog = require("../../src/shared/Config/Catalog")
local DemoBrands = require("../../src/shared/Config/DemoBrands")
local Products = require("../../src/shared/Config/Products")
local Store = require("../../src/shared/Config/Store")
local Strings = require("../../src/shared/Localization/Strings")

local DemoEquip = require("../../src/shared/Config/DemoEquip")
local DealerLogic = require("../../src/shared/Logic/DealerLogic")
local Estate = require("../../src/shared/Config/Estate")

return function(t)
	t.describe("Vitrine dos equipamentos (leva 3)", function()
		t.it("as 21 peças têm ponto, nome, corredor e não se sobrepõem", function()
			local used, n = {}, 0
			for _, e in DemoEquip.entries() do
				local item = Catalog.get(e.i) :: any
				t.truthy(item, e.i)
				if item.layer == "object" then
					for x = e.x, e.x + item.w - 1 do
						for z = e.z, e.z + item.d - 1 do
							t.truthy(not used[`{x},{z}`], `{e.i} em cima de {used[`{x},{z}`]}`)
							t.truthy(x >= 40 and x <= 59 and z <= 39, `{e.i}: fora das parcelas`)
							used[`{x},{z}`] = e.i
						end
					end
				end
			end
			for _, spot in DemoEquip.SPOTS do
				local item = Catalog.get(spot.key) :: any
				t.eq(used[`{spot.x},{spot.z}`], spot.key)
				-- A câmera não pode cair dentro de outra peça.
				local x = math.floor(spot.x + item.w / 2)
				local z = math.floor(spot.z + item.d / 2 + spot.dist / Estate.CELL)
				t.truthy(not used[`{x},{z}`], `{spot.key}: câmera dentro de {used[`{x},{z}`]}`)
				for _, lang in { "pt-br", "en" } do
					t.truthy(Strings.TABLES[lang][`item.{spot.key}`], `{lang} {spot.key}`)
				end
				n += 1
			end
			t.eq(n, 21)
			for _, car in DemoEquip.CARS do
				t.truthy(DealerLogic.stockCost(car), car)
			end
			for _, id in DemoEquip.PARTS do
				t.truthy(Products.get(id), id)
			end
		end)
	end)

	t.describe("Vitrine das marcas", function()
		local at = {}
		for _, e in DemoBrands.entries() do
			if (Catalog.get(e.i) :: any).layer ~= "floor" then
				at[`{e.x},{e.z}`] = e.i
			end
		end

		t.it("cada ponto acha uma peça e tem texto pt e en", function()
			for _, spot in DemoBrands.SPOTS do
				t.truthy(at[`{spot.x},{spot.z}`], spot.key)
				for _, lang in { "pt-br", "en" } do
					t.truthy(Strings.TABLES[lang][`dev.brands.{spot.key}`], `{lang} {spot.key}`)
				end
			end
		end)

		t.it("cada expositor tem um produto que ele aceita por seção", function()
			for cell, goods in DemoBrands.GOODS do
				local d = Store.DISPLAYS[at[cell]]
				t.truthy(d, cell)
				t.eq(#goods, d.sections or 1, cell)
				for _, id in goods do
					local p = Products.get(id) :: any
					t.truthy(p and Store.ACCEPTS[d.kind][p.display], `{cell}: {id}`)
				end
			end
			for cell, id in at do
				t.truthy(not Store.DISPLAYS[id] or DemoBrands.GOODS[cell], `{id} vazio`)
			end
		end)
	end)
end
