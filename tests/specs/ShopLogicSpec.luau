--!strict
local Products = require("../../src/shared/Config/Products")
local Store = require("../../src/shared/Config/Store")
local Catalog = require("../../src/shared/Config/Catalog")
local ShopLogic = require("../../src/shared/Logic/ShopLogic")

local function newShop(): any
	return {
		stock = {},
		deliveries = {},
		lotSeq = 0,
		shelves = {},
		open = false,
		rating = { avg = 0, n = 0 },
		stats = { sales = 0, units = 0, customers = 0, lost = 0 },
	}
end

local function store(): { [string]: any }
	return {
		door = { i = "wall_door", x = 1, z = 0, r = 0, t = 1 },
		till = { i = "checkout", x = 2, z = 2, r = 0, t = 1 },
		s1 = { i = "shelf", x = 3, z = 3, r = 0, t = 1 },
		s2 = { i = "shelf_wide", x = 5, z = 3, r = 0, t = 1 },
		f1 = { i = "fridge", x = 8, z = 3, r = 0, t = 1 },
	}
end

-- Gerador determinístico (LCG) para os testes.
local function rngFrom(seed: number): () -> number
	local state = seed
	return function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

local function run(sim, shop, layout, seconds, rng)
	local all = {}
	for _ = 1, seconds * 2 do
		for _, e in ShopLogic.step(sim, shop, layout, 0.5, rng, Products, Store) do
			table.insert(all, e)
		end
	end
	return all
end

local function unitsOnShelves(shop): number
	local n = 0
	for _, s in shop.shelves do
		n += s.u
	end
	return n
end

return function(t)
	t.describe("ShopLogic (prateleiras, loja e clientes)", function()
		t.it("expositores e caixas existem no catálogo de construção", function()
			for id in Store.DISPLAYS do
				t.truthy(Catalog.get(id), id)
			end
			for id in Store.CHECKOUTS do
				t.truthy(Catalog.get(id), id)
			end
			for id in Store.DOORS do
				t.truthy(Catalog.get(id), id)
			end
		end)

		t.it("repor leva caixas inteiras do depósito, respeitando tipo e capacidade", function()
			local shop = newShop()
			shop.stock = { soda_can = 10, pasta = 1 }
			local layout = store()
			local ok, err = ShopLogic.stockShelf(shop, layout, "s1", "soda_can", Products, Store)
			t.falsy(ok)
			t.eq(err, "wrong_display")
			local ok2, _, units =
				ShopLogic.stockShelf(shop, layout, "f1", "soda_can", Products, Store)
			t.truthy(ok2)
			t.eq(units, 60) -- 5 caixas de 12 na geladeira de 60
			t.eq(shop.stock.soda_can, 5)
			local _, err3 = ShopLogic.stockShelf(shop, layout, "f1", "soda_can", Products, Store)
			t.eq(err3, "full")
			t.truthy(ShopLogic.stockShelf(shop, layout, "s1", "pasta", Products, Store))
			t.eq(shop.stock.pasta, nil)
			local _, err4 = ShopLogic.stockShelf(shop, layout, "s1", "pasta", Products, Store)
			t.eq(err4, "no_stock")
			local _, err5 = ShopLogic.stockShelf(shop, layout, "door", "pasta", Products, Store)
			t.eq(err5, "not_display")
		end)

		t.it("repor tudo preenche cada expositor com produto compatível", function()
			local shop = newShop()
			shop.stock = { cookies = 10, juice_box = 3, ice_cream = 2 }
			local total = ShopLogic.restockAll(shop, store(), Products, Store)
			t.truthy(total > 0)
			t.eq(shop.shelves.s1.p, "cookies")
			t.eq(shop.shelves.f1.p, "juice_box")
			t.eq(shop.shelves.s1.u, 48)
		end)

		t.it("abrir exige porta, caixa e algo exposto", function()
			local shop = newShop()
			local layout = store()
			local ok, req = ShopLogic.requirements(shop, layout, Store)
			t.falsy(ok)
			t.truthy(req.door and req.checkout)
			t.falsy(req.stocked)
			shop.stock = { pasta = 2 }
			ShopLogic.restockAll(shop, layout, Products, Store)
			t.truthy(ShopLogic.requirements(shop, layout, Store))
			layout.till = nil
			t.falsy(ShopLogic.requirements(shop, layout, Store))
		end)

		t.it("loja fechada não recebe clientes", function()
			local shop = newShop()
			local sim = ShopLogic.newSim()
			local events = run(sim, shop, store(), 120, rngFrom(1))
			t.eq(#events, 0)
		end)

		t.it("clientes compram, pagam e as unidades vendidas batem com a receita", function()
			local shop = newShop()
			local layout = store()
			shop.stock = { pasta = 10, cookies = 10, soda_can = 10 }
			ShopLogic.restockAll(shop, layout, Products, Store)
			shop.open = true
			local before = unitsOnShelves(shop)
			local sim = ShopLogic.newSim()
			local events = run(sim, shop, layout, 600, rngFrom(42))
			local sold, revenue, sales = 0, 0, 0
			for _, e in events do
				if e.kind == "sale" then
					sales += 1
					sold += e.units :: number
					revenue += e.amount :: number
					t.truthy((e.stars :: number) >= 1 and (e.stars :: number) <= 5)
				end
			end
			t.truthy(sales > 10, `vendas: {sales}`)
			-- O que saiu das prateleiras (perfil) = exatamente o que foi pago.
			t.eq(before - unitsOnShelves(shop), sold)
			t.truthy(revenue > 0)
			t.truthy(#sim.customers <= Store.MAX_CUSTOMERS)
		end)

		t.it("sem caixa os clientes desistem e devolvem tudo à prateleira", function()
			local shop = newShop()
			local layout = store()
			shop.stock = { pasta = 10 }
			ShopLogic.restockAll(shop, layout, Products, Store)
			layout.till = nil
			shop.open = true
			local before = unitsOnShelves(shop)
			local sim = ShopLogic.newSim()
			local events = run(sim, shop, layout, 300, rngFrom(7))
			for _, e in events do
				t.truthy(e.kind ~= "sale", "não há venda sem caixa")
			end
			ShopLogic.closeAll(sim)
			t.eq(unitsOnShelves(shop), before)
		end)

		t.it("dono sai: o que não foi pago continua na prateleira", function()
			local shop = newShop()
			local layout = store()
			shop.stock = { pasta = 10, cookies = 10 }
			ShopLogic.restockAll(shop, layout, Products, Store)
			shop.open = true
			local before = unitsOnShelves(shop)
			local sim = ShopLogic.newSim()
			local sold = 0
			for _, e in run(sim, shop, layout, 40, rngFrom(3)) do
				if e.kind == "sale" then
					sold += e.units :: number
				end
			end
			ShopLogic.closeAll(sim)
			t.eq(unitsOnShelves(shop) + sold, before)
			t.eq(next(sim.reserved), nil)
		end)

		t.it("prateleira vendida devolve caixas inteiras ao depósito", function()
			local shop = newShop()
			shop.shelves = { gone = { p = "pasta", u = 45 } }
			ShopLogic.reconcile(shop, store(), Products, Store)
			t.eq(shop.shelves.gone, nil)
			t.eq(shop.stock.pasta, 2) -- 45 un. = 2 caixas de 20 (5 avulsas se perdem)
		end)

		t.it("nota: média móvel e chegada maior com nota alta", function()
			local shop = newShop()
			ShopLogic.addRating(shop, 5, Store)
			ShopLogic.addRating(shop, 3, Store)
			t.eq(shop.rating.avg, 4)
			local good = ShopLogic.arrivalsPerMinute(shop, Store)
			shop.rating = { avg = 1, n = 10 }
			t.truthy(ShopLogic.arrivalsPerMinute(shop, Store) < good)
		end)
	end)
end
