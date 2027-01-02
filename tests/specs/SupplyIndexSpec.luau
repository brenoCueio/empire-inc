--!strict
-- Árvore de categorias, filtros, busca e estoque do fornecedor (V50).
local Products = require("../../src/shared/Config/Products")
local Machines = require("../../src/shared/Config/Machines")
local Store = require("../../src/shared/Config/Store")
local SupplyTree = require("../../src/shared/Config/SupplyTree")
local SupplyBook = require("../../src/shared/Logic/SupplyBook")
local SupplyIndex = require("../../src/shared/Logic/SupplyIndex")
local Strings = require("../../src/shared/Localization/Strings")

local function text(key: string, locale: string): string?
	return Strings.TABLES[locale][key]
end

return function(t)
	local index = SupplyIndex.build(Products, text, "pt-br")
	local function context(extra: { [string]: any }?): any
		local book: any = SupplyBook.new()
		book.sold = {}
		local c: any = {
			book = book,
			have = {},
			owned = {},
			cash = 1000,
			level = 1,
			store = Store,
		}
		for k, v in extra or {} do
			c[k] = v
		end
		return c
	end
	local function ids(list: { any }): { [string]: boolean }
		local out = {}
		for _, e in list do
			out[e.id] = true
		end
		return out
	end

	t.describe("SupplyTree (categorias do fornecedor)", function()
		t.it("todo produto cai num lugar que existe e tem nome nas duas línguas", function()
			local nodes: { [string]: boolean } = {}
			for _, sector in SupplyTree.SECTORS do
				nodes[sector.id] = false
				for _, group in sector.groups do
					nodes[`{sector.id}.{group.id}`] = false
					for _, sub in group.subs do
						nodes[`{sector.id}.{group.id}.{sub}`] = false
					end
				end
			end
			for node in nodes do
				for _, locale in { "pt-br", "en" } do
					t.truthy(text(`supplycat.{node}`, locale), `{locale} supplycat.{node}`)
				end
			end
			for _, e in index.list do
				t.truthy(nodes[e.at] ~= nil, `{e.id} em {e.at}`)
				nodes[e.at] = true
			end
			t.eq(
				index.count.market
					+ index.count.food
					+ index.count.sweet
					+ index.count.electronics
					+ index.count.fashion
					+ index.count.jewelry
					+ index.count.auto,
				#index.list,
				"a soma dos setores é a lista inteira"
			)
		end)

		t.it("exemplos da diretriz no lugar certo e pouca coisa em Outros", function()
			for id, at in
				{
					rice_bag = "market.grocery.rice",
					pasta = "market.grocery.pasta",
					soda_can = "market.drinks.soda",
					water_bottle = "market.drinks.water",
					ice_cream = "market.frozen.icecream",
					bananas = "market.produce.fruit",
					part_oil = "auto.parts.fluids",
					acai_pulp = "sweet.acai.base",
					elec_tablet = "electronics.devices.devices",
				}
			do
				t.eq(index.byId[id].at, at, id)
			end
			local other = 0
			for node, n in index.count do
				if string.match(node, "%.other$") then
					other += n
				end
			end
			t.truthy(other < #index.list * 0.02, `{other} produtos em Outros`)
		end)
	end)

	t.describe("SupplyIndex (lista, filtros e busca)", function()
		t.it("busca por nome, marca, termo parecido e com erro de digitação", function()
			local function found(query: string): { [string]: number }
				return SupplyIndex.search(index, query, text)
			end
			t.truthy(found("refri").soda_can, "refri")
			t.truthy(found("macarrão").pasta, "nome com acento")
			t.truthy(found("macarao").pasta, "erro de digitação")
			t.truthy(found("bolacha").cookies, "termo parecido")
			t.truthy(next(found("bravana cola")) ~= nil, "marca + produto")
			t.eq(next(found("xyzxyz")), nil)
		end)

		t.it("categoria e filtros combinam", function()
			local c = context({
				have = {
					soda_can = { shelf = 2, storage = 0, dock = 0, transit = 24 },
					pasta = { shelf = 0, storage = 120, dock = 0, transit = 0 },
				},
				owned = { fridge = true },
			})
			c.book.fav.pasta = true
			c.book.got.rice_bag = 100
			local function pick(node: string?, f: { string }, sort: string?): { any }
				return SupplyIndex.select(index, node, { sort = sort, f = f }, nil, c, 200)
			end
			t.eq(#pick(nil, {}), #index.list)
			t.eq(#pick("market.drinks", {}), index.count["market.drinks"])
			t.truthy(ids(pick(nil, { "low" })).soda_can)
			t.falsy(ids(pick(nil, { "low" })).pasta)
			t.truthy(ids(pick(nil, { "out" })).rice_bag)
			t.truthy(ids(pick(nil, { "transit" })).soda_can)
			t.eq(#pick(nil, { "stored" }), 1)
			t.eq(#pick(nil, { "fav", "stored" }), 1)
			t.eq(#pick(nil, { "fav", "transit" }), 0)
			t.truthy(ids(pick(nil, { "recent" })).rice_bag)
			t.falsy(ids(pick(nil, { "never" })).rice_bag)
			local eq = ids(pick(nil, { "equipment" }))
			t.truthy(eq.soda_can and not eq.pasta, "só geladeira construída")
			for _, e in pick(nil, { "afford" }) do
				t.truthy(e.product.unlockLevel <= 1 and e.cost <= 1000, e.id)
			end
			local cheap = pick("market.drinks", {}, "cheap")
			for n = 2, #cheap do
				t.truthy(cheap[n - 1].cost <= cheap[n].cost)
			end
			local margin = pick("market.drinks", {}, "margin")
			for n = 2, #margin do
				t.truthy(margin[n - 1].margin >= margin[n].margin)
			end
			t.eq(#pick("market.drinks", {}, "name"), #cheap)
		end)

		t.it("soma o que o jogador tem em cada lugar", function()
			local have = SupplyIndex.have({
				stock = { soda_can = 2 },
				partial = { soda_can = 5 },
				dock = { soda_can = 1 },
				dockOpen = { soda_can = 3 },
				pending = { { p = "soda_can", b = 2, u = 17 } },
				orders = { { o = 1, l = { { p = "soda_can", u = 10, g = 4, c = 12 } } } },
			}, { { p = "soda_can", u = 7 } }, { cargo = { soda_can = 1 } }, Products)
			local h = have.soda_can
			t.eq(h.storage, 29)
			t.eq(h.dock, 15)
			t.eq(h.shelf, 7)
			t.eq(h.transit, 17 + 6 + 12)
		end)

		t.it("completar estoque pede só o que falta", function()
			local c = context({
				have = { soda_can = { shelf = 2, storage = 0, dock = 0, transit = 3 } },
			})
			local list = { index.byId.soda_can, index.byId.pasta }
			local lines = SupplyIndex.topUp(list, c, 50)
			t.eq(lines[1].u, 45)
			t.eq(lines[2].u, 50)
			t.eq(SupplyIndex.topUp(list, c)[1].u, 7)
		end)

		t.it("todo produto comprável tem onde ser vendido", function()
			for _, e in index.list do
				t.truthy(#SupplyIndex.sellers(e.product, Store) > 0, e.id)
			end
			local soda = SupplyIndex.sellers(index.byId.soda_can.product, Store)
			t.truthy(#soda > 0)
			local machine = false
			for _, id in soda do
				machine = machine or Machines.LIST[id] ~= nil
			end
			t.truthy(machine, "máquina de bebidas também vende refrigerante")
		end)
	end)
end
