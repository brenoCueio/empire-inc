--!strict
local FleetLogic = require("../../src/shared/Logic/FleetLogic")
local Vehicles = require("../../src/shared/Config/Vehicles")

return function(t: any)
	t.describe("FleetLogic (frota de veículos)", function()
		t.it("começa só com a picape e compra respeitando nível e saldo", function()
			local f = FleetLogic.new()
			t.truthy(FleetLogic.isValid(f, Vehicles))
			t.eq(FleetLogic.active(f, Vehicles).id, "pickup")
			local ok, err = FleetLogic.canBuy(f, "van", 1, 1e9, Vehicles)
			t.eq(ok, false)
			t.eq(err, "locked")
			ok, err = FleetLogic.canBuy(f, "van", 5, 100, Vehicles)
			t.eq(err, "no_funds")
			local price
			ok, err, price = FleetLogic.canBuy(f, "van", 5, 1e9, Vehicles)
			t.truthy(ok)
			t.eq(price, Vehicles.VAN.price)
			FleetLogic.commitBuy(f, "van")
			ok, err = FleetLogic.canBuy(f, "van", 5, 1e9, Vehicles)
			t.eq(err, "owned")
			t.eq(select(2, FleetLogic.canBuy(f, "pickup", 50, 1e9, Vehicles)), "unknown")
			t.eq(select(2, FleetLogic.canBuy(f, "jet", 50, 1e9, Vehicles)), "unknown")
		end)

		t.it("troca de veículo só se tiver e se a carga couber", function()
			local f = FleetLogic.new()
			t.eq(select(2, FleetLogic.select(f, "truck", 0, Vehicles)), "not_owned")
			FleetLogic.commitBuy(f, "truck")
			t.truthy(FleetLogic.select(f, "truck", 30, Vehicles))
			t.eq(FleetLogic.active(f, Vehicles).capacity, 40)
			t.eq(select(2, FleetLogic.select(f, "pickup", 30, Vehicles)), "cargo")
			t.eq(f.active, "truck")
			t.truthy(FleetLogic.select(f, "pickup", 12, Vehicles))
		end)

		t.it("valida o perfil salvo", function()
			t.eq(FleetLogic.isValid({ owned = { pickup = true }, active = "van" }, Vehicles), false)
			t.eq(FleetLogic.isValid({ owned = { jet = true }, active = "jet" }, Vehicles), false)
			t.eq(FleetLogic.isValid({ owned = { pickup = 1 }, active = "pickup" }, Vehicles), false)
			t.truthy(
				FleetLogic.isValid(
					{ owned = { pickup = true, van = true }, active = "van" },
					Vehicles
				)
			)
		end)

		t.it("veículos maiores levam mais e andam mais devagar", function()
			for i = 2, #Vehicles.FLEET do
				local a, b = Vehicles.FLEET[i - 1], Vehicles.FLEET[i]
				t.truthy(b.capacity > a.capacity and b.maxSpeed < a.maxSpeed)
				t.truthy((b.price or 0) > (a.price or 0))
			end
			t.eq(Vehicles.MAX_CAPACITY, 40)
		end)
	end)
end
