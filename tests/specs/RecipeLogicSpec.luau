--!strict
local RecipeLogic = require("../../src/shared/Logic/RecipeLogic")
local ShopLogic = require("../../src/shared/Logic/ShopLogic")
local Products = require("../../src/shared/Config/Products")
local Store = require("../../src/shared/Config/Store")
local Strings = require("../../src/shared/Localization/Strings")

local MENU = RecipeLogic.ACAI

return function(t)
	t.describe("RecipeLogic (açaí por receita)", function()
		t.it("cardápio do balcão: desliga tamanho/adicional, nunca o último tamanho", function()
			local layout = { s1 = { i = "acai_station", x = 1, z = 1, f = 0, r = 0, t = 1 } }
			local shop: any = { station = {} }
			t.truthy(ShopLogic.setMenu(shop, layout, "s1", "acai_700", false, Store))
			t.truthy(ShopLogic.setMenu(shop, layout, "s1", "pacoca", false, Store))
			t.falsy(ShopLogic.menuOn(shop, "s1", "acai_700"))
			t.truthy(ShopLogic.menuOn(shop, "s1", "acai_300"))
			for _, size in MENU.sizes do
				if size.id ~= "acai_300" and size.id ~= "acai_700" then
					t.truthy(ShopLogic.setMenu(shop, layout, "s1", size.id, false, Store))
				end
			end
			local ok, err = ShopLogic.setMenu(shop, layout, "s1", "acai_300", false, Store)
			t.falsy(ok)
			t.eq(err, "last_size")
			local _, bad = ShopLogic.setMenu(shop, layout, "s1", "bacon", false, Store)
			t.eq(bad, "unknown_item")
			local _, notSt = ShopLogic.setMenu(shop, layout, "nope", "acai_300", false, Store)
			t.eq(notSt, "not_station")
			t.truthy(ShopLogic.isMenuValid(shop.menuOff))
			-- Religar volta ao padrão e limpa o salvo.
			ShopLogic.setMenu(shop, layout, "s1", "pacoca", true, Store)
			for _, size in MENU.sizes do
				ShopLogic.setMenu(shop, layout, "s1", size.id, true, Store)
			end
			t.eq(shop.menuOff.s1, nil)
			t.falsy(ShopLogic.isMenuValid({ s1 = { x = false } }))
		end)

		t.it("todo cardápio: ingrediente tem custo, capacidade e quem o abastece", function()
			for name, menu in RecipeLogic.MENUS :: any do
				local keys: { [string]: boolean } = {}
				for _, size in menu.sizes do
					t.eq((Products.get(size.id) :: any).refPrice, size.price, size.id)
					keys[size.cup] = true
					for k in size.base do
						keys[k] = true
					end
					local cost = RecipeLogic.cost(menu, { size = size.id })
					t.truthy(cost > 0 and cost < size.price * 0.6, `{size.id}: custo {cost}`)
				end
				for k in menu.extras do
					keys[k] = true
					t.truthy(menu.cost[k] < menu.extraPrice, `{k} sem margem`)
				end
				for _, k in menu.flavors or {} do
					keys[k] = true
					t.truthy(Strings.get(`recipe.flavor.{k}`, "en") ~= `recipe.flavor.{k}`, k)
				end
				for k in keys do
					local p = Products.ingredientFor(k) :: any
					t.truthy(p and menu.cost[k] and Store.STATION_CAP[k], `{name}: {k}`)
					t.truthy(Store.STATION_CAP[k] >= p.ingredient.per, `{k} não cabe`)
				end
			end
		end)

		t.it("sabor troca o creme na mesma medida e soma no preço", function()
			local stock = { acai = 1000, cream = 0, cream_strawberry = 500, cup_500 = 2 }
			local order = { size = "acai_500", flavor = "cream_strawberry" }
			t.eq(RecipeLogic.price(MENU, order), 24)
			t.eq(RecipeLogic.price(MENU, { size = "acai_500", flavor = "cream" }), 22)
			local done = RecipeLogic.assemble(stock, MENU, order)
			t.eq(done.price, 24)
			t.eq(stock.cream_strawberry, 400)
			t.eq(stock.acai, 650)
			local _, why = RecipeLogic.check(stock, MENU, { size = "acai_500", flavor = "sugo" })
			t.eq(why, "bad_flavor")
		end)

		t.it("caixa de 10 litros de polpa rende 28 copos de 500 ml", function()
			local pulp = Products.get("acai_pulp") :: any
			local q, size = RecipeLogic.portion(MENU, "acai")
			t.eq(size, "acai_500")
			t.eq(pulp.unitsPerBox * pulp.ingredient.per, 10000)
			t.eq(10000 // q, 28)
			t.eq((RecipeLogic.portion(MENU, "cream_choco")), 100)
			t.eq((RecipeLogic.portion(MENU, "cup_150")), 1)
			t.eq((RecipeLogic.portion(MENU, "gummies")), 20)
			t.eq(RecipeLogic.unitOf("cream_choco"), "ml")
			t.eq(RecipeLogic.unitOf("plate"), "un")
			t.eq(RecipeLogic.unitOf("granola"), "g")
		end)

		t.it("faltou: oferece outro sabor ligado antes de diminuir o copo", function()
			local stock = { acai = 2000, cream = 500, cream_choco = 500, cup_500 = 3, cup_300 = 3 }
			local order = { size = "acai_500", flavor = "cream_milk", extras = { granola = 20 } }
			local function allowed(id: string): boolean
				return id ~= "cream"
			end
			local other = RecipeLogic.substitute(stock, MENU, order, allowed) :: any
			t.eq(other.size, "acai_500")
			t.eq(other.flavor, "cream_choco")
			stock.cup_500 = 0
			t.eq((RecipeLogic.substitute(stock, MENU, order, allowed) :: any).size, "acai_300")
			stock.cream_choco = 0
			t.eq(RecipeLogic.substitute(stock, MENU, order, allowed), nil)
		end)

		t.it("nunca desliga o último sabor; sem sabor ligado e em estoque nada sai", function()
			local layout = { s1 = { i = "acai_station", x = 1, z = 1, f = 0, r = 0, t = 1 } }
			local shop: any =
				{ station = { s1 = { acai = 8000, cream = 3000, cream_milk = 300, cup_500 = 50 } } }
			local function n500(): number
				return (ShopLogic.servable(shop, "s1", "acai")[4] :: any).n
			end
			t.eq(n500(), 22)
			for _, id in MENU.flavors do
				if id ~= "cream_milk" then
					t.truthy(ShopLogic.setMenu(shop, layout, "s1", id, false, Store))
				end
			end
			t.eq(n500(), 3)
			local _, err = ShopLogic.setMenu(shop, layout, "s1", "cream_milk", false, Store)
			t.eq(err, "last_flavor")
			t.truthy(ShopLogic.isMenuValid(shop.menuOff))
		end)

		t.it("repositor: copos e base primeiro, e pote menor que a caixa também", function()
			local layout = { s1 = { i = "acai_station", x = 1, z = 1, f = 0, r = 0, t = 1 } }
			local shop: any = {
				shelves = {},
				station = {},
				stock = { acai_granola = 1, acai_cream_milk = 1, acai_cup_500 = 1 },
			}
			local got = {}
			for _ = 1, 3 do
				local _, id = ShopLogic.restockOne(shop, layout, Products, Store)
				table.insert(got, tostring(id))
			end
			t.eq(got[1], "acai_cup_500")
			table.sort(got)
			t.eq(table.concat(got, ","), "acai_cream_milk,acai_cup_500,acai_granola")
			t.eq(shop.station.s1.granola, 2000)
		end)

		t.it("500 ml usa 350 de açaí e 100 de creme; adicionais em gramas com limite", function()
			local stock = { acai = 1000, cream = 300, cup_500 = 2, granola = 100 }
			local r =
				RecipeLogic.assemble(stock, MENU, { size = "acai_500", extras = { granola = 30 } })
			t.truthy(r)
			t.eq(stock.acai, 650)
			t.eq(stock.cream, 200)
			t.eq(stock.granola, 70)
			t.eq(stock.cup_500, 1)
			t.eq(r.price, 22 + 3)
			t.truthy(r.margin > 0 and r.cost > 0)
			local _, why =
				RecipeLogic.assemble(stock, MENU, { size = "acai_500", extras = { granola = 70 } })
			t.eq(why, "too_much")
			t.eq(stock.acai, 650, "recusa não baixa nada")
		end)

		t.it(
			"duas estações e a última porção: só uma monta, a outra ganha alternativa",
			function()
				local stock = { acai = 600, cream = 160, cup_500 = 2, cup_300 = 2 }
				local a = RecipeLogic.assemble(stock, MENU, { size = "acai_500" })
				local b, why, alt = RecipeLogic.assemble(stock, MENU, { size = "acai_500" })
				t.truthy(a)
				t.eq(b, nil)
				t.eq(why, "no_acai")
				t.eq(alt, "acai_300")
			end
		)

		t.it("sem o copo certo, avisa antes de pagar; tirar o creme não consome creme", function()
			local stock = { acai = 2000, cream = 0, cup_300 = 1 }
			local ok, why = RecipeLogic.check(stock, MENU, { size = "acai_500" })
			t.falsy(ok)
			t.eq(why, "no_cup")
			local r =
				RecipeLogic.assemble(stock, MENU, { size = "acai_300", remove = { cream = true } })
			t.truthy(r)
			t.eq(stock.cream, 0)
			t.eq(
				(select(2, RecipeLogic.needs(MENU, { size = "acai_300", extras = { ouro = 5 } }))),
				"bad_extra"
			)
		end)
	end)
end
