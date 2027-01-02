--!strict
local PaidParking = require("../../src/shared/Config/PaidParking")
local ParkingFee = require("../../src/shared/Logic/ParkingFee")
local SpotLogic = require("../../src/shared/Logic/SpotLogic")

return function(t: any)
	t.describe("Estacionamento pago", function()
		t.it("a tarifa cresce por minuto começado e para no teto", function()
			t.eq(ParkingFee.fee(1), PaidParking.BASE + PaidParking.PER_MINUTE)
			t.eq(ParkingFee.fee(60), ParkingFee.fee(1))
			t.eq(ParkingFee.fee(61), PaidParking.BASE + 2 * PaidParking.PER_MINUTE)
			t.eq(ParkingFee.fee(36_000), PaidParking.MAX)
		end)
		t.it("cobra conforme a escolha do dono", function()
			local buyer, visitor = { t = 90, bought = true }, { t = 90, bought = false }
			t.eq(ParkingFee.charge("free", visitor), 0)
			t.eq(ParkingFee.charge("buyers", buyer), 0)
			t.eq(ParkingFee.charge("buyers", visitor), ParkingFee.fee(90))
			t.eq(ParkingFee.charge("all", buyer), ParkingFee.fee(90))
		end)
		t.it("diz o que falta para cobrar, e sem isso o movimento não cai", function()
			local layout: { [string]: any } = {}
			local function missing(off: any?): string?
				return ParkingFee.survey(layout, SpotLogic.isSpot, off).missing
			end
			t.eq(missing(), "spot")
			layout.a = { i = "parking_spot" }
			t.eq(missing(), "meter")
			layout.b = { i = "parking_kiosk" }
			t.eq(missing(), "gate")
			t.eq(ParkingFee.demand("all", ParkingFee.survey(layout, SpotLogic.isSpot)), 1)
			layout.c = { i = "parking_gate" }
			t.eq(missing(), nil)
			t.eq(missing({ b = true }), "access")
			layout.d = { i = "parking_meter" }
			local s = ParkingFee.survey(layout, SpotLogic.isSpot)
			t.eq(s.covered, 45)
			t.truthy(ParkingFee.demand("all", s) < ParkingFee.demand("buyers", s))
			t.eq(ParkingFee.demand("free", s), 1)
		end)
		t.it("perfil sem a escolha começa grátis; escolha desconhecida é recusada", function()
			t.eq(ParkingFee.mode(nil), "free")
			t.eq(ParkingFee.mode({ mode = "all" }), "all")
			t.truthy(ParkingFee.isValid(nil))
			t.truthy(not ParkingFee.isValid({ mode = "gold" }))
			t.truthy(not ParkingFee.isValid("all"))
		end)
	end)
end
