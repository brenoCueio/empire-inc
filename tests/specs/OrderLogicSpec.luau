--!strict
-- Compra por unidade (V50): conversão em caixas, preço, três modos, caixas
-- incompletas do centro até o depósito e o caderno de compras.
local Products = require("../../src/shared/Config/Products")
local OrderLogic = require("../../src/shared/Logic/OrderLogic")
local StockLogic = require("../../src/shared/Logic/StockLogic")
local SupplyBook = require("../../src/shared/Logic/SupplyBook")
local ProfileSchema = require("../../src/server/Core/ProfileSchema")

local LAYOUT: { [string]: any } = {
	p1 = { i = "pallet_rack", x = 1, z = 1, f = 0, r = 0, t = 1 },
	p2 = { i = "pallet_rack", x = 2, z = 1, f = 0, r = 0, t = 1 },
	p3 = { i = "loading_dock", x = 3, z = 1, f = 0, r = 0, t = 1 },
}

local function shop(): any
	return {
		stock = {},
		dock = {},
		cargo = {},
		deliveries = {},
		lotSeq = 0,
		shelves = {},
	}
end

-- Unidades de um produto somando todos os lugares físicos.
local function units(s: any, id: string): number
	local per = Products.get(id).unitsPerBox
	local n = ((s.stock[id] or 0) + (s.dock[id] or 0) + (s.cargo[id] or 0)) * per
	for _, key in { "partial", "dockOpen", "cargoOpen" } do
		n += (s[key] and s[key][id]) or 0
	end
	for _, d in s.deliveries do
		if d.p == id then
			n += d.u or d.b * per
		end
	end
	for _, order in s.orders or {} do
		for _, line in order.l do
			if line.p == id then
				n += line.u - line.g
			end
		end
	end
	if s.hand and s.hand.p == id then
		n += s.hand.u
	end
	return n
end

return function(t)
	t.describe("OrderLogic (compra por unidade)", function()
		t.it("converte unidades em caixas (exemplos da diretriz, 12 por caixa)", function()
			for _, case in
				{
					{ 5, 0, 5, 1 },
					{ 17, 1, 5, 2 },
					{ 50, 4, 2, 5 },
					{ 100, 8, 4, 9 },
					{ 24, 2, 0, 2 },
				}
			do
				local full, rest, boxes = OrderLogic.split(case[1], 12)
				t.eq(full, case[2])
				t.eq(rest, case[3])
				t.eq(boxes, case[4])
			end
		end)

		t.it("caixa cheia custa igual a antes; fração nunca sai mais barata", function()
			for _, p in Products.LIST do
				if OrderLogic.buyable(p) then
					t.eq(OrderLogic.goods(p, p.unitsPerBox * 3), StockLogic.loadCost(p, 3), p.id)
					local q = OrderLogic.quote(
						{ { p = p.id, u = p.unitsPerBox * 3 } },
						"delivery",
						Products,
						{}
					)
					t.eq(q.total, StockLogic.orderCost(p, 3, Products), p.id)
					t.truthy(OrderLogic.goods(p, 1) * p.unitsPerBox >= p.boxCost, p.id)
					t.truthy(OrderLogic.goods(p, 1) >= 1, p.id)
				end
			end
		end)

		t.it("recusa linhas malformadas do cliente", function()
			local many = {}
			for n = 1, OrderLogic.MAX_LINES + 1 do
				many[n] = { p = `x{n}`, u = 1 }
			end
			for _, bad in
				{
					"x" :: any,
					{},
					many,
					{ a = { p = "soda_can", u = 1 } },
					{ { p = "soda_can", u = 0 } },
					{ { p = "soda_can", u = -5 } },
					{ { p = "soda_can", u = 1.5 } },
					{ { p = "soda_can", u = 0 / 0 } },
					{ { p = "soda_can", u = math.huge } },
					{ { p = "soda_can", u = OrderLogic.MAX_UNITS + 1 } },
					{ { p = 3, u = 1 } },
					{ { p = "soda_can", u = 1 }, { p = "soda_can", u = 2 } },
				}
			do
				t.eq(OrderLogic.parse(bad), nil)
			end
			local good = OrderLogic.parse({ { p = "soda_can", u = 17, price = 0 } }) :: any
			t.eq(good[1].u, 17)
			t.eq(good[1].price, nil, "campo extra não passa")
		end)

		t.it(
			"três modos: entrega tem acréscimo, motorista tem salário, retirada não",
			function()
				local lines = { { p = "soda_can", u = 100 }, { p = "water_bottle", u = 50 } }
				local vehicle = { capacity = 12, maxSpeed = 60 }
				local pickup = OrderLogic.quote(lines, "pickup", Products, { vehicle = vehicle })
				t.eq(pickup.boxes, 14)
				t.eq(pickup.trips, 2)
				t.eq(pickup.freight, 0)
				t.eq(pickup.units, 150)
				t.eq(pickup.revenue, 100 * 6 + 50 * 3)
				t.eq(pickup.profit, pickup.revenue - pickup.total)
				local driver = OrderLogic.quote(lines, "driver", Products, {
					vehicle = vehicle,
					driver = { salary = 7 },
					tripSeconds = 110,
				})
				t.eq(driver.seconds, 220)
				t.eq(driver.freight, math.ceil(7 * 220 / 60))
				local delivery = OrderLogic.quote(lines, "delivery", Products, {})
				t.truthy(delivery.freight > 0)
				t.eq(
					OrderLogic.quote(lines, "delivery", Products, { freeDelivery = true }).freight,
					0
				)
				for _, q in { pickup, driver, delivery } do
					local sum = 0
					for _, n in OrderLogic.byBusiness(q, Products, "minimarket") do
						sum += n
					end
					t.eq(sum, q.total, "a divisão por negócio fecha")
				end
			end
		)

		t.it("valida nível, doca, espaço e limites", function()
			local s = shop()
			local function check(lines: any, mode: string?, layout: any?): string?
				return (
					OrderLogic.validate(s, layout or LAYOUT, lines, mode or "delivery", 1, Products)
				)
			end
			t.eq(check({ { p = "soda_can", u = 5 } }), nil)
			t.eq(check({ { p = "nada", u = 5 } }), "unknown_product")
			t.eq(check({ { p = "soda_can", u = 5 } }, "grátis"), "invalid")
			t.eq(check({ { p = "soda_can", u = 5 } }, nil, {}), "no_dock")
			t.eq(check({ { p = "soda_can", u = 5 } }, nil, { a = LAYOUT.p3 }), "no_storage")
			t.eq(check({ { p = "soda_can", u = 48 * 12 } }), nil)
			t.eq(check({ { p = "soda_can", u = 48 * 12 + 1 } }), "no_space")
			for n = 1, OrderLogic.MAX_WAITING do
				local q = OrderLogic.quote({ { p = "soda_can", u = 1 } }, "pickup", Products, {})
				OrderLogic.placePickup(s, q, n, Products)
			end
			t.eq(check({ { p = "soda_can", u = 5 } }, "pickup"), "too_many_waiting")
			t.eq(check({ { p = "soda_can", u = 5 } }), nil)
			t.eq(
				check({ { p = "soda_can", u = 44 * 12 } }),
				"no_space",
				"pedidos pagos guardam o espaço"
			)
		end)
	end)

	t.describe("Caixas incompletas (do centro ao depósito)", function()
		t.it("entrega de 17: 1 cheia e 1 com 5 na doca, e o estoquista guarda as duas", function()
			local s = shop()
			local q = OrderLogic.quote({ { p = "soda_can", u = 17 } }, "delivery", Products, {})
			OrderLogic.placeDelivery(s, q, 1, 100, 300)
			t.eq(units(s, "soda_can"), 17)
			t.eq(#StockLogic.deliverDue(s, 399, Products), 0)
			t.eq(#StockLogic.deliverDue(s, 400, Products), 1)
			t.eq(s.dock.soda_can, 1)
			t.eq(s.dockOpen.soda_can, 5)
			t.eq(StockLogic.dockBoxes(s), 2)
			while StockLogic.stockerMove(s, LAYOUT, Products) do
				t.eq(units(s, "soda_can"), 17)
			end
			t.eq(s.stock.soda_can, 1)
			t.eq(s.partial.soda_can, 5)
			t.eq(StockLogic.dockBoxes(s), 0)
		end)

		t.it("duas sobras que somam uma caixa viram caixa cheia", function()
			local s = shop()
			for n = 1, 2 do
				local q = OrderLogic.quote({ { p = "soda_can", u = 7 } }, "delivery", Products, {})
				OrderLogic.placeDelivery(s, q, n, 0, 10)
			end
			StockLogic.deliverDue(s, 10, Products)
			t.eq(s.dock.soda_can, 1)
			t.eq(s.dockOpen.soda_can, 2)
		end)

		t.it("retirada: várias viagens, sem perder nem cobrar de novo", function()
			local s = shop()
			local q = OrderLogic.quote(
				{ { p = "soda_can", u = 100 }, { p = "water_bottle", u = 50 } },
				"pickup",
				Products,
				{}
			)
			OrderLogic.placePickup(s, q, 7, Products)
			t.truthy(StockLogic.isOrdersValid(s.orders))
			t.eq(StockLogic.reserved(s), 14)
			local moved, done = StockLogic.collectOrders(s, 12)
			t.eq(moved, 12)
			t.eq(#done, 0)
			t.eq(units(s, "soda_can"), 100)
			t.eq(units(s, "water_bottle"), 50)
			t.eq((StockLogic.collectOrders(s, 12)), 0, "veículo cheio")
			StockLogic.unloadCargo(s, LAYOUT, Products)
			t.eq(StockLogic.cargoCount(s), 0)
			moved, done = StockLogic.collectOrders(s, 12)
			t.eq(moved, 2)
			t.eq(done[1], 7)
			t.eq(s.orders, nil)
			StockLogic.unloadCargo(s, LAYOUT, Products)
			t.eq(s.dock.soda_can, 8)
			t.eq(s.dockOpen.soda_can, 4)
			t.eq(s.dockOpen.water_bottle, 2)
		end)

		t.it("motorista: viagens em sequência respeitam a capacidade", function()
			local s = shop()
			local q = OrderLogic.quote(
				{ { p = "soda_can", u = 100 }, { p = "water_bottle", u = 50 } },
				"driver",
				Products,
				{ vehicle = { capacity = 12, maxSpeed = 60 }, tripSeconds = 60 }
			)
			OrderLogic.placeDriver(s, q, 3, 0, "pickup", 12, 60, Products)
			local perTrip: { [number]: number } = {}
			local cost = 0
			for _, d in s.deliveries do
				perTrip[d.due] = (perTrip[d.due] or 0) + d.b
				cost += d.cost
			end
			t.eq(perTrip[60], 12)
			t.eq(perTrip[120], 2)
			t.eq(cost, q.goods)
			t.eq(units(s, "soda_can"), 100)
			local _, lots = StockLogic.pending(s)
			t.eq(lots, 1, "um pedido conta uma vez")
			StockLogic.deliverDue(s, 120, Products)
			t.eq(units(s, "soda_can"), 100)
			t.eq(units(s, "water_bottle"), 50)
		end)

		t.it("pegar na mão: a incompleta sai primeiro e volta inteira", function()
			local s = shop()
			s.dock.soda_can = 1
			s.dockOpen = { soda_can = 5 }
			t.truthy((StockLogic.take(s, "dock", "soda_can", Products)))
			t.eq(s.hand.u, 5)
			t.eq(units(s, "soda_can"), 17)
			t.truthy((StockLogic.store(s, LAYOUT, Products, Products)))
			t.eq(s.partial.soda_can, 5)
			t.eq(units(s, "soda_can"), 17)
		end)

		t.it("depósito cheio ainda junta a incompleta, mas não caixa cheia", function()
			local s = shop()
			s.stock.soda_can = 48
			s.dock.soda_can = 1
			s.dockOpen = { soda_can = 5 }
			t.truthy(StockLogic.stockerMove(s, LAYOUT, Products))
			t.eq(s.partial.soda_can, 5)
			t.falsy(StockLogic.stockerMove(s, LAYOUT, Products))
			t.eq(s.dock.soda_can, 1)
		end)
	end)

	t.describe("SupplyBook (caderno de compras)", function()
		t.it("perfil sem a chave vale; com ela, é conferida", function()
			local p = ProfileSchema.default(0)
			t.truthy((ProfileSchema.validate(p)))
			local book = SupplyBook.of(p)
			t.eq(SupplyBook.noteOrder(book, { { p = "soda_can", u = 17 } }, 1000), 1)
			SupplyBook.setFavorite(book, "soda_can", true)
			SupplyBook.noteSold(book, { soda_can = 3 }, 86400)
			SupplyBook.saveList(book, "Semana", { { p = "soda_can", u = 5 } })
			book.view = SupplyBook.cleanView({ sort = "cheap", f = { "low", "fav" } })
			t.truthy((ProfileSchema.validate(p)))
			book.no = -1
			t.falsy((ProfileSchema.validate(p)))
		end)

		t.it("carrinho: guarda só produto conhecido e some quando esvazia", function()
			local p = ProfileSchema.default(0)
			local book = SupplyBook.of(p)
			local lines = OrderLogic.parseCart({ { p = "soda_can", u = 5 }, { p = "x", u = 1 } })
			SupplyBook.setCart(book, lines :: any, function(id)
				return id == "soda_can"
			end)
			t.eq(#book.cart, 1)
			t.eq(book.cart[1].u, 5)
			t.truthy((ProfileSchema.validate(p)))
			SupplyBook.setCart(book, OrderLogic.parseCart({}) :: any, function()
				return true
			end)
			t.eq(book.cart, nil)
			t.eq(OrderLogic.parseCart({ { p = "soda_can", u = 0 } }), nil)
			book.cart = { { p = "soda_can", u = 0 } }
			t.falsy((ProfileSchema.validate(p)))
		end)

		t.it("vendas recentes somam hoje e ontem e esquecem o resto", function()
			local book = SupplyBook.new()
			SupplyBook.noteSold(book, { a = 2 }, 0)
			SupplyBook.noteSold(book, { a = 3 }, 86400)
			t.eq(SupplyBook.recentSales(book, 86400).a, 5)
			t.eq(SupplyBook.recentSales(book, 86400 * 2).a, 3)
			t.eq(SupplyBook.recentSales(book, 86400 * 3).a, nil)
			SupplyBook.noteSold(book, { a = 1 }, 86400 * 5)
			t.eq(SupplyBook.recentSales(book, 86400 * 5).a, 1)
		end)

		t.it("não cresce sem fim e recusa filtro desconhecido", function()
			local book = SupplyBook.new()
			for n = 1, SupplyBook.MAX_GOT + 20 do
				SupplyBook.noteOrder(book, { { p = `x{n}`, u = 1 } }, n)
			end
			local n = 0
			for _ in book.got do
				n += 1
			end
			t.eq(n, SupplyBook.MAX_GOT)
			t.eq(book.got.x1, nil)
			t.eq(SupplyBook.cleanView({ sort = "hack", f = {} }), nil)
			t.eq(SupplyBook.cleanView({ f = { "hack" } }), nil)
			for k = 1, SupplyBook.MAX_LISTS do
				t.truthy(SupplyBook.saveList(book, `l{k}`, {}))
			end
			t.falsy(SupplyBook.saveList(book, "mais uma", {}))
			t.truthy(SupplyBook.saveList(book, "l1", {}), "mesmo nome substitui")
			t.truthy(SupplyBook.deleteList(book, "l2"))
		end)
	end)
end
