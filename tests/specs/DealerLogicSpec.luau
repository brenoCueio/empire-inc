--!strict
local DealerLogic = require("../../src/shared/Logic/DealerLogic")

return function(t)
	t.describe("DealerLogic (concessionária fictícia)", function()
		t.it("reservar o último veículo impede nova reserva", function()
			local d = DealerLogic.new()
			t.truthy(DealerLogic.stock(d, "v1", "sedan", 0))
			t.falsy(DealerLogic.stock(d, "v1", "suv", 0)) -- vaga ocupada
			t.truthy(DealerLogic.reserve(d, "v1", 1, 10))
			t.falsy(DealerLogic.reserve(d, "v1", 2, 11))
			t.eq(DealerLogic.choose(d, 1e9, 1, 0), nil) -- nada livre para outro
			-- Só quem tem a chave faz o teste e compra.
			t.falsy(DealerLogic.startTest(d, "v1", 2, 12))
			t.eq(DealerLogic.sell(d, "v1", 2, 12), nil)
			t.truthy(DealerLogic.isValid(d))
		end)

		t.it("teste cancelado devolve à vaga, registra condição e libera a chave", function()
			local d = DealerLogic.new()
			DealerLogic.stock(d, "v1", "compact", 0)
			DealerLogic.reserve(d, "v1", 7, 5)
			t.truthy(DealerLogic.startTest(d, "v1", 7, 6))
			t.truthy(DealerLogic.cancel(d, "v1", 7))
			local car = d.lot.v1
			t.eq(car.status, "lot")
			t.eq(car.by, nil)
			t.eq(car.wear, 1)
			-- Outro comprador já pode reservar.
			t.truthy(DealerLogic.reserve(d, "v1", 8, 7))
		end)

		t.it("venda acontece uma vez, com margem e desconto por desgaste", function()
			local d = DealerLogic.new()
			DealerLogic.stock(d, "v1", "sedan", 0)
			d.lot.v1.wear = 2
			DealerLogic.reserve(d, "v1", 3, 86400 * 2)
			DealerLogic.startTest(d, "v1", 3, 86400 * 2)
			local sale = DealerLogic.sell(d, "v1", 3, 86400 * 2)
			t.truthy(sale)
			t.eq(sale.price, math.floor(40_500 * 0.96 + 0.5))
			t.eq(sale.cost, 32_900)
			t.eq(sale.margin, sale.price - 32_900)
			t.eq(sale.days, 2)
			t.eq(DealerLogic.sell(d, "v1", 3, 86400 * 2), nil)
			t.eq(d.sold, 1)
		end)

		t.it("reserva esquecida expira e o carro volta ao pátio", function()
			local d = DealerLogic.new()
			DealerLogic.stock(d, "v1", "suv", 0)
			DealerLogic.stock(d, "v2", "pickup", 0)
			DealerLogic.reserve(d, "v1", 1, 100)
			DealerLogic.reserve(d, "v2", 2, 250)
			local freed = DealerLogic.expire(d, 100 + DealerLogic.RESERVE_TTL + 1)
			t.eq(table.concat(freed, ","), "v1")
			t.eq(d.lot.v1.status, "lot")
			t.eq(d.lot.v2.status, "reserved")
		end)

		t.it("comprador compara pelo orçamento e pela necessidade", function()
			local d = DealerLogic.new()
			DealerLogic.stock(d, "a", "compact", 0)
			DealerLogic.stock(d, "b", "sedan", 0)
			DealerLogic.stock(d, "c", "pickup", 0)
			DealerLogic.stock(d, "e", "suv", 0)
			t.eq(DealerLogic.choose(d, 30_000, 4, 1), "a")
			t.eq(DealerLogic.choose(d, 45_000, 5, 2), "b")
			-- Precisa de caçamba: os dois baratos não servem, vai à picape.
			t.eq(DealerLogic.choose(d, 70_000, 5, 3), "c")
			-- Família grande: SUV.
			t.eq(DealerLogic.choose(d, 70_000, 7, 0), "e")
			t.eq(DealerLogic.choose(d, 10_000, 1, 0), nil)
		end)

		t.it("validador recusa estados impossíveis", function()
			local d = DealerLogic.new()
			DealerLogic.stock(d, "v1", "sedan", 0)
			d.lot.v1.status = "reserved"
			t.falsy(DealerLogic.isValid(d)) -- reservado sem chave
			d.lot.v1.by = 1
			t.truthy(DealerLogic.isValid(d))
			d.lot.v1.m = "real_brand"
			t.falsy(DealerLogic.isValid(d))
		end)
	end)
end
