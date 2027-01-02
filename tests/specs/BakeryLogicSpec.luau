--!strict
local Bakery = require("../../src/shared/Config/Bakery")
local Catalog = require("../../src/shared/Config/Catalog")
local Products = require("../../src/shared/Config/Products")
local Store = require("../../src/shared/Config/Store")
local Strings = require("../../src/shared/Localization/Strings")
local BakeryLogic = require("../../src/shared/Logic/BakeryLogic")
local ShopLogic = require("../../src/shared/Logic/ShopLogic")

local function newShop(): any
	return { shelves = {}, stock = {}, partial = {}, dock = {}, deliveries = {}, staff = {} }
end

local function plan(): { [string]: any }
	return {
		oven = { i = "oven_industrial", x = 2, z = 2, r = 0, f = 0 },
		wood = { i = "pizza_oven", x = 6, z = 2, r = 0, f = 0 },
		case = { i = "bread_rack", x = 10, z = 2, r = 0, f = 0 },
		rack = { i = "pallet_rack", x = 14, z = 2, r = 0, f = 0 },
	}
end

local function fill(shop: any, pid: string, recipe: string, times: number)
	shop.ovens = shop.ovens or {}
	shop.ovens[pid] = shop.ovens[pid] or { s = {}, j = {} }
	for key, q in BakeryLogic.recipe(recipe, Bakery).needs do
		shop.ovens[pid].s[key] = (shop.ovens[pid].s[key] or 0) + q * times
	end
end

return function(t)
	t.describe("Padaria (produção própria)", function()
		t.it("receitas completas: ingrediente, rendimento, preço, lucro e textos", function()
			for _, r in Bakery.RECIPES do
				local p = Products.get(r.id) :: any
				t.truthy(p and p.display == "bakery", r.id)
				t.truthy(table.find(Bakery.GROUPS, r.group), r.id)
				t.truthy(r.seconds > 0)
				local cost = BakeryLogic.cost(r, Products)
				local revenue = p.refPrice * p.unitsPerBox
				-- Assar sai mais barato que comprar pronto, sem ser quase de graça.
				t.truthy(cost < p.boxCost, `{r.id}: assar custa {cost}, pronto {p.boxCost}`)
				t.truthy(cost >= revenue * 0.2 and cost <= revenue * 0.45, `{r.id}: {cost}`)
				for key, q in r.needs do
					t.truthy(Products.ingredientFor(key), `{r.id}: {key}`)
					-- Com meio pote o repositor já pode trazer mais: nunca trava.
					t.truthy(q <= Bakery.CAP[key] / 2, `{r.id}: {key} não cabe`)
				end
			end
			for id, oven in Bakery.OVENS do
				t.truthy(Catalog.get(id), id)
				for group in oven.groups do
					t.truthy(table.find(Bakery.GROUPS, group))
				end
			end
			for _, locale in { "pt-br", "en" } do
				for _, g in Bakery.GROUPS do
					t.truthy(Strings.TABLES[locale][`oven.group.{g}`])
				end
			end
		end)

		t.it("ciclo manual: assa no tempo certo e a fornada sai na mão, uma vez", function()
			local shop, layout = newShop(), plan()
			t.eq(
				select(2, BakeryLogic.start(shop, layout, "oven", "bake_roll", Bakery)),
				"no_ingredients"
			)
			fill(shop, "oven", "bake_roll", 3)
			t.truthy(BakeryLogic.start(shop, layout, "oven", "bake_roll", Bakery))
			t.truthy(BakeryLogic.start(shop, layout, "oven", "bake_roll", Bakery))
			t.eq(select(2, BakeryLogic.start(shop, layout, "oven", "bake_roll", Bakery)), "no_slot")
			t.eq(shop.ovens.oven.s.bk_flour, 2000)
			t.eq(#BakeryLogic.step(shop, layout, 44, Bakery), 0)
			t.eq(
				select(2, BakeryLogic.take(shop, layout, "oven", "bake_roll", Products, Bakery)),
				"not_ready"
			)
			t.eq(#BakeryLogic.step(shop, layout, 2, Bakery), 2)
			t.eq(#BakeryLogic.step(shop, layout, 60, Bakery), 0)
			t.truthy(BakeryLogic.take(shop, layout, "oven", "bake_roll", Products, Bakery))
			t.eq(shop.hand.u, 24)
			t.eq(
				select(2, BakeryLogic.take(shop, layout, "oven", "bake_roll", Products, Bakery)),
				"hands_full"
			)
			t.truthy(ShopLogic.fillFromHand(shop, layout, "case", Products, Store))
			t.eq(shop.shelves.case.u, 24)
			t.eq(shop.hand, nil)
			t.eq(shop.baked.n.bake_roll, 24)
			t.truthy(BakeryLogic.isValid(shop.ovens, shop.baked))
		end)

		t.it("forno a lenha: mais rápido, uma fornada e sem doces", function()
			local shop, layout = newShop(), plan()
			fill(shop, "wood", "bake_cake", 1)
			fill(shop, "wood", "bake_roll", 2)
			t.eq(
				select(2, BakeryLogic.start(shop, layout, "wood", "bake_cake", Bakery)),
				"wrong_oven"
			)
			t.truthy(BakeryLogic.start(shop, layout, "wood", "bake_roll", Bakery))
			t.eq(#BakeryLogic.step(shop, layout, 36, Bakery), 1)
			t.eq(select(2, BakeryLogic.start(shop, layout, "wood", "bake_roll", Bakery)), "no_slot")
			local chocolate = Products.get("bk_chocolate")
			t.eq(
				select(2, BakeryLogic.add(shop, layout, "wood", chocolate, 1, Bakery)),
				"wrong_ingredient"
			)
		end)

		t.it("padeiro: assa o que falta, leva à vitrine e não exagera", function()
			local shop, layout = newShop(), plan()
			fill(shop, "oven", "bake_roll", 6)
			for _ = 1, 400 do
				local p = BakeryLogic.bakerPlan(shop, layout, Products, Store, Bakery)
				if p then
					t.truthy(
						BakeryLogic.bakerApply(shop, layout, p, Products, Store, Bakery),
						p.kind
					)
				end
				BakeryLogic.step(shop, layout, 5, Bakery)
			end
			t.eq(shop.shelves.case.p, "bake_roll")
			t.eq(shop.shelves.case.u, 24)
			t.eq(BakeryLogic.onHand(shop, "bake_roll", Products), Bakery.TARGET * 24)
			-- Receita desligada: vende tudo e ninguém assa mais.
			t.truthy(BakeryLogic.setRecipe(shop, layout, "oven", "bake_roll", false, Bakery))
			-- (A baguete usa os mesmos ingredientes e pode ocupar a vitrine vazia.)
			shop.shelves, shop.stock, shop.partial = {}, {}, {}
			local other = BakeryLogic.bakerPlan(shop, layout, Products, Store, Bakery)
			t.truthy(other == nil or other.product ~= "bake_roll")
		end)

		t.it("padeiro não assa o que não tem vitrine: forno nunca fica preso", function()
			local shop, layout = newShop(), plan()
			-- Depósito cheio, uma vitrine com pão de queijo e dois fornos.
			shop.stock.soda_can = 24
			shop.shelves.case = { p = "cheese_bread", u = 24 }
			for _, r in Bakery.RECIPES do
				fill(shop, "oven", r.id, 4)
				fill(shop, "wood", r.id, 4)
			end
			local sold = 0
			for i = 1, 600 do
				if i % 24 == 0 then
					fill(shop, "oven", "cheese_bread", 1)
				end
				local p = BakeryLogic.bakerPlan(shop, layout, Products, Store, Bakery)
				if p then
					t.eq(p.product, "cheese_bread")
					BakeryLogic.bakerApply(shop, layout, p, Products, Store, Bakery)
				end
				BakeryLogic.step(shop, layout, 5, Bakery)
				if shop.shelves.case.u > 0 then
					shop.shelves.case.u -= 1
					sold += 1
				end
			end
			t.truthy(sold > 24 * 5, `vendeu {sold}`)
			-- Uma vitrine livre: só uma receita nova entra, mesmo com dois fornos.
			shop.ovens.oven.j, shop.ovens.wood.j = {}, {}
			shop.shelves.case = nil
			local first = BakeryLogic.bakerPlan(shop, layout, Products, Store, Bakery) :: any
			BakeryLogic.bakerApply(shop, layout, first, Products, Store, Bakery)
			local second = BakeryLogic.bakerPlan(shop, layout, Products, Store, Bakery) :: any
			t.eq(second and second.product, first.product)
		end)

		t.it("Finanças: a venda do que saiu do forno é da padaria, com o custo dela", function()
			local shop: any = newShop()
			shop.baked = { n = { cheese_bread = 24 }, lost = {}, own = { cheese_bread = 2 } }
			local p = Products.get("cheese_bread") :: any
			local each = p.boxCost / p.unitsPerBox
			-- 3 vendidos, 2 da casa; o café não entra.
			local sold = { cheese_bread = 3, soda_can = 1 }
			local own = BakeryLogic.ownSales(shop, { cheese_bread = 9, soda_can = 4 }, sold, Bakery)
			t.eq(own.cheese_bread, 6)
			t.eq(own.soda_can, nil)
			t.eq(shop.baked.own.cheese_bread, 2)
			local costs = { cheese_bread = each * 3, soda_can = 1 }
			local ownCosts = BakeryLogic.soldCosts(shop, costs, sold, Products, Bakery)
			t.truthy(math.abs(costs.cheese_bread - ownCosts.cheese_bread - each) < 1e-6)
			t.eq(ownCosts.soda_can, nil)
			t.eq(shop.baked.own.cheese_bread, nil)
		end)

		t.it("sem vitrine livre nem depósito, a fornada espera no forno", function()
			local shop, layout = newShop(), plan()
			layout.rack = nil
			shop.shelves.case = { p = "croissant", u = 24 }
			fill(shop, "oven", "bake_roll", 1)
			BakeryLogic.start(shop, layout, "oven", "bake_roll", Bakery)
			BakeryLogic.step(shop, layout, 50, Bakery)
			t.eq(BakeryLogic.bakerPlan(shop, layout, Products, Store, Bakery), nil)
			local p = { kind = "take", pid = "oven", product = "bake_roll" }
			t.falsy(BakeryLogic.bakerApply(shop, layout, p, Products, Store, Bakery))
			t.eq(#shop.ovens.oven.j, 1)
		end)

		t.it("repositor traz só o que completa uma receita ligada", function()
			local shop, layout = newShop(), plan()
			-- Queijo da lanchonete, sem polvilho: fica no depósito.
			shop.stock.snack_cheese = 2
			t.eq(BakeryLogic.restockPlan(shop, layout, Products, Bakery), nil)
			for _, id in { "bk_flour", "bk_yeast", "bk_butter", "bk_sugar" } do
				shop.stock[id] = 1
			end
			for _ = 1, 20 do
				local pid, id = BakeryLogic.restockPlan(shop, layout, Products, Bakery)
				if not pid or not id then
					break
				end
				t.truthy(BakeryLogic.restockApply(shop, layout, Products, Bakery, pid, id), id)
			end
			t.eq(shop.stock.snack_cheese, 2)
			local flour = 0
			for _, oven in shop.ovens do
				flour += oven.s.bk_flour or 0
			end
			t.eq(flour, 20000)
			t.eq(shop.stock.bk_flour, nil)
		end)

		t.it("vender o forno devolve ingredientes e fornadas", function()
			local shop, layout = newShop(), plan()
			fill(shop, "oven", "bake_roll", 5)
			BakeryLogic.start(shop, layout, "oven", "bake_roll", Bakery)
			BakeryLogic.step(shop, layout, 50, Bakery)
			BakeryLogic.start(shop, layout, "oven", "bake_roll", Bakery)
			layout.oven = nil
			BakeryLogic.reconcile(shop, layout, Products, Bakery)
			t.eq(shop.ovens.oven, nil)
			t.eq(shop.stock.bake_roll, 1)
			-- 4 fornadas de farinha (8 kg) = 1 saco de 5 kg; o resto não fecha saco.
			t.eq(shop.partial.bk_flour, 1)
			t.eq(shop.partial.bk_butter, nil)
		end)

		t.it("custo do vendido: assado vale os ingredientes, comprado vale a caixa", function()
			local shop = newShop()
			shop.baked = { n = { bake_roll = 24 }, lost = {}, own = { bake_roll = 24 } }
			local p = Products.get("bake_roll") :: any
			local costs = { bake_roll = 30 * p.boxCost / 24, soda_can = 5 }
			BakeryLogic.soldCosts(shop, costs, { bake_roll = 30, soda_can = 1 }, Products, Bakery)
			local batch = BakeryLogic.cost(BakeryLogic.recipe("bake_roll", Bakery), Products)
			t.truthy(math.abs(costs.bake_roll - (batch + 6 * p.boxCost / 24)) < 1e-6)
			t.eq(costs.soda_can, 5)
			t.eq(shop.baked.own.bake_roll, nil)
		end)

		t.it("perfil estranho é recusado", function()
			t.truthy(BakeryLogic.isValid(nil, nil))
			t.falsy(BakeryLogic.isValid({ p1 = { s = { bk_flour = -1 }, j = {} } }, nil))
			t.falsy(BakeryLogic.isValid({ p1 = { s = {}, j = { { r = 1, t = 2 } } } }, nil))
			t.falsy(BakeryLogic.isValid(nil, { n = {} }))
		end)
	end)
end
