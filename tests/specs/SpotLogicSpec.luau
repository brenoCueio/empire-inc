--!strict
local BuildLogic = require("../../src/shared/Logic/BuildLogic")
local Catalog = require("../../src/shared/Config/Catalog")
local ParkingSpots = require("../../src/shared/Config/ParkingSpots")
local ProgressionSim = require("../../src/shared/Logic/ProgressionSim")
local SpotLogic = require("../../src/shared/Logic/SpotLogic")

return function(t)
	t.describe("Compra das vagas", function()
		t.it("segue a curva aprovada", function()
			t.eq(SpotLogic.price(1), 1000)
			t.eq(SpotLogic.price(2), 2000)
			t.eq(SpotLogic.price(3), 5000)
			t.eq(SpotLogic.price(4), 11000)
			t.eq(SpotLogic.price(40), 14000000)
			-- Os mesmos valores que a simulação apresentou ao Breno.
			local sim =
				ProgressionSim.designPrices(ProgressionSim.PROFILES.free1h, { 1000, 2000, 5000 })
			t.eq(#ParkingSpots.PRICES, #sim)
			for n, price in sim do
				t.eq(ParkingSpots.PRICES[n], price, `vaga {n}`)
			end
		end)
		t.it("não para na 40ª: sobe sempre, em valores inteiros, até o teto", function()
			t.eq(SpotLogic.price(41), 15000000)
			for n = 41, 400 do
				local p = SpotLogic.price(n)
				t.eq(p, math.floor(p))
				t.truthy(p >= SpotLogic.price(n - 1), `vaga {n}`)
				t.truthy(p <= ParkingSpots.MAX_PRICE)
			end
			t.eq(SpotLogic.price(400), ParkingSpots.MAX_PRICE)
		end)
		t.it("vaga guardada volta de graça e a próxima segue a curva", function()
			local layout = { a = { i = "parking_spot" }, b = { i = "shelf" } }
			t.eq(SpotLogic.priceOf(layout, 1, "parking_spot"), 2000)
			t.eq(SpotLogic.priceOf(layout, 3, "parking_spot"), 0)
			t.eq(SpotLogic.priceOf({}, 3, "parking_spot"), 0)
			layout.c = { i = "parking_spot" }
			layout.d = { i = "parking_spot" }
			t.eq(SpotLogic.priceOf(layout, 3, "parking_spot"), 11000)
			t.eq(SpotLogic.priceOf(layout, 3, "shelf"), nil)
		end)
		t.it("capacidade: 3 sem vaga, 5 por vaga, teto de 200", function()
			t.eq(SpotLogic.capacity(0), 3)
			t.eq(SpotLogic.capacity(1), 5)
			t.eq(SpotLogic.capacity(36), 180)
			t.eq(SpotLogic.capacity(40), 200)
			t.eq(SpotLogic.capacity(75), 200)
		end)
		t.it("construção cobra a curva; cópia não compra vaga", function()
			local ctx: any = {
				getItem = Catalog.get,
				gridN = 100,
				maxFloors = 10,
				maxItems = 5000,
				ownsCell = function()
					return true
				end,
				floorAllowed = function()
					return true
				end,
				priceOf = function(layout, id)
					return SpotLogic.priceOf(layout, 1, id)
				end,
			}
			local layout: any = { a = { i = "parking_spot", x = 0, z = 0, f = 0, r = 0, t = 0 } }
			local _, err = BuildLogic.validatePlace(layout, ctx, "parking_spot", 9, 0, 0, 0, 1999)
			t.eq(err, "insufficient_funds")
			t.truthy(BuildLogic.validatePlace(layout, ctx, "parking_spot", 9, 0, 0, 0, 2000))
			t.truthy(BuildLogic.validatePlace({}, ctx, "parking_spot", 9, 0, 0, 0, 0))
			local _, copyErr = BuildLogic.validateCopyGroup(layout, ctx, { "a" }, 9, 0, 1e9)
			t.eq(copyErr, "parking_buy")
		end)
		t.it("mover tira o asfalto próprio da vaga antiga", function()
			local estate = {
				layout = { a = { i = "parking_spot", x = 0, z = 0, f = 0, r = 0, t = 0, o = true } },
			}
			BuildLogic.move(estate, "a", 5, 5, 0, 0)
			t.eq(estate.layout.a.o, nil)
		end)
	end)
end
