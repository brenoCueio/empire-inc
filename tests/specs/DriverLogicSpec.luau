--[[
	Motoristas da frota (fila 23): só veículo próprio e fora de uso, uma
	viagem por vez, tempo de viagem menor que a entrega do fornecedor.
]]
local DriverLogic = require("../../src/shared/Logic/DriverLogic")
local Vehicles = require("../../src/shared/Config/Vehicles")
local Products = require("../../src/shared/Config/Products")

return function(t)
	t.describe("Motoristas da frota (fila 23)", function()
		t.it("só veículo próprio que o jogador não está usando", function()
			local shop = {
				fleet = { owned = { pickup = true, van = true }, active = "pickup" },
				deliveries = {},
			}
			local id = Products.LIST[1].id
			t.truthy(DriverLogic.validate(shop, "van", id, 24, 99, Vehicles, Products))
			t.eq(
				select(2, DriverLogic.validate(shop, "pickup", id, 12, 99, Vehicles, Products)),
				"active"
			)
			t.eq(
				select(2, DriverLogic.validate(shop, "truck", id, 12, 99, Vehicles, Products)),
				"not_owned"
			)
			t.eq(
				select(2, DriverLogic.validate(shop, "van", id, 25, 99, Vehicles, Products)),
				"boxes"
			)
			t.eq(
				select(2, DriverLogic.validate(shop, "van", "nada", 5, 99, Vehicles, Products)),
				"unknown_product"
			)
		end)

		t.it("uma viagem por vez por veículo; desligado não sai", function()
			local shop = {
				drivers = {
					van = { p = "pasta", b = 24, on = true },
					truck = { p = "rice_bag", b = 40, on = false },
				},
				deliveries = {},
			}
			local ready = DriverLogic.ready(shop)
			t.eq(#ready, 1)
			t.eq(ready[1], "van")
			shop.deliveries.L1 = { p = "pasta", b = 24, due = 0, cost = 1, d = "van" }
			t.eq(#DriverLogic.ready(shop), 0)
			t.truthy(DriverLogic.isValid(shop.drivers, Vehicles))
			t.falsy(DriverLogic.isValid({ boat = { p = "x", b = 1, on = true } }, Vehicles))
		end)

		t.it("viagem mais curta que a entrega do fornecedor", function()
			for _, v in Vehicles.FLEET do
				local s = DriverLogic.tripSeconds(v, Vehicles.DRIVER)
				t.truthy(s > 60 and s < Products.DELIVERY_SECONDS, `{v.id}: {s} s`)
			end
		end)
	end)
end
