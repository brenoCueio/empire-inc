-- Vitrine das marcas do Modo de teste (Config/DemoBrands).
local Catalog = require("../../src/shared/Config/Catalog")
local DemoBrands = require("../../src/shared/Config/DemoBrands")
local Products = require("../../src/shared/Config/Products")
local Store = require("../../src/shared/Config/Store")
local Strings = require("../../src/shared/Localization/Strings")

return function(t)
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
