--!strict
local Products = require("../../src/shared/Config/Products")
local WorkshopLogic = require("../../src/shared/Logic/WorkshopLogic")

local function shopWith(stock: { [string]: number }): any
	return { stock = stock, partial = {} }
end

local function units(shop, id)
	return WorkshopLogic.unitsInStock(shop, id, Products)
end

return function(t)
	t.describe("WorkshopLogic (oficina e autopeças)", function()
		t.it("com oficina, toda peça de serviço fica reservada no depósito", function()
			t.eq(next(WorkshopLogic.reservedParts(nil)), nil)
			local w = WorkshopLogic.new()
			local reserved = WorkshopLogic.reservedParts(w)
			for _, s in WorkshopLogic.SERVICES do
				for id in s.parts do
					t.truthy((reserved[id] or 0) > 0, id)
				end
			end
		end)

		t.it("peças existem no catálogo e o serviço cobre o custo das peças", function()
			for _, s in WorkshopLogic.SERVICES do
				local cost = 0
				for id, n in s.parts do
					local p = Products.get(id)
					t.truthy(p, id)
					cost += (p :: any).boxCost / (p :: any).unitsPerBox * n
				end
				t.truthy(s.price > cost, `{s.id}: {s.price} > {cost}`)
			end
		end)

		t.it("box com mecânico conclui 1,5× mais rápido; o outro box segue normal", function()
			local shop = shopWith({})
			local w = WorkshopLogic.new()
			WorkshopLogic.accept(w, shop, "wash", Products) -- 20 s, sem peças
			WorkshopLogic.accept(w, shop, "wash", Products)
			local speed = { b1 = 1.5 }
			local done = WorkshopLogic.step(w, shop, { "b1", "b2" }, 14, Products, speed)
			t.eq(#done, 1)
			done = WorkshopLogic.step(w, shop, { "b1", "b2" }, 6, Products, speed)
			t.eq(#done, 1)
		end)

		t.it("aceite separa as peças; concluir paga uma vez e não devolve nada", function()
			local shop = shopWith({ part_oil = 1, part_oil_filter = 1 })
			local w = WorkshopLogic.new()
			local id = WorkshopLogic.accept(w, shop, "oil_change", Products) :: string
			t.eq(w.orders[id].status, "queued")
			t.eq(units(shop, "part_oil"), 5) -- caixa de 6 aberta
			t.eq(units(shop, "part_oil_filter"), 9)
			local done = {}
			for _ = 1, 40 do
				for _, d in WorkshopLogic.step(w, shop, { "b1" }, 1, Products) do
					table.insert(done, d)
				end
			end
			t.eq(#done, 1)
			t.eq(done[1].price, 180)
			t.eq(w.orders[id], nil)
			t.eq(units(shop, "part_oil"), 5)
		end)

		t.it("sem peça a ordem espera e o box atende outro serviço", function()
			local shop = shopWith({ part_wiper = 1 })
			local w = WorkshopLogic.new()
			local brakes = WorkshopLogic.accept(w, shop, "brakes", Products) :: string
			local wipers = WorkshopLogic.accept(w, shop, "wipers", Products) :: string
			t.eq(w.orders[brakes].status, "waiting")
			WorkshopLogic.step(w, shop, { "b1" }, 0.1, Products)
			t.eq(w.orders[wipers].status, "bay")
			t.eq(w.orders[brakes].status, "waiting")
			-- Peça chega: a ordem volta para a fila.
			shop.stock.part_brake_pads = 1
			WorkshopLogic.step(w, shop, { "b1" }, 0.1, Products)
			t.eq(w.orders[brakes].status, "queued")
			t.eq(units(shop, "part_brake_pads"), 5)
		end)

		t.it("cancelar antes de concluir devolve as peças e não cobra", function()
			local shop = shopWith({ part_tire = 1 })
			local w = WorkshopLogic.new()
			local id = WorkshopLogic.accept(w, shop, "tires", Products) :: string
			t.eq(units(shop, "part_tire"), 0)
			WorkshopLogic.step(w, shop, { "b1" }, 10, Products)
			t.eq(w.orders[id].status, "bay")
			t.truthy(WorkshopLogic.cancel(w, shop, id, Products))
			t.eq(shop.stock.part_tire, 1) -- a caixa fecha de novo
			t.eq(shop.partial.part_tire, nil)
			for _ = 1, 100 do
				t.eq(#WorkshopLogic.step(w, shop, { "b1" }, 1, Products), 0)
			end
			t.falsy(WorkshopLogic.cancel(w, shop, id, Products))
		end)

		t.it("box removido no meio devolve a ordem à fila; validador", function()
			local shop = shopWith({ part_battery = 1 })
			local w = WorkshopLogic.new()
			local id = WorkshopLogic.accept(w, shop, "battery", Products) :: string
			WorkshopLogic.step(w, shop, { "b1" }, 1, Products)
			t.eq(w.orders[id].bay, "b1")
			WorkshopLogic.step(w, shop, {}, 1, Products)
			t.eq(w.orders[id].status, "queued")
			t.eq(w.orders[id].held.part_battery, 1)
			t.truthy(WorkshopLogic.isValid(w))
			w.orders[id].held.part_battery = 0.5
			t.falsy(WorkshopLogic.isValid(w))
		end)
	end)
end
