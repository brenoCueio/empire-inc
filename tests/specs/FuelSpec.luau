--!strict
local Catalog = require("../../src/shared/Config/Catalog")
local Fuel = require("../../src/shared/Config/Fuel")
local Infra = require("../../src/shared/Config/Infra")
local Build = require("../../src/shared/Logic/BuildLogic")
local FuelLogic = require("../../src/shared/Logic/FuelLogic")
local Parking = require("../../src/shared/Logic/Parking")
local SpotLogic = require("../../src/shared/Logic/SpotLogic")

local function survey(layout: any, off: any?): FuelLogic.Survey
	return FuelLogic.survey(layout, Catalog, Build, Infra.BAYS, Parking.areas, Fuel, off)
end

local function half(): number
	return 0.5
end

-- Roda o posto e soma os eventos por tipo.
local function run(sim: any, saved: any, s: any, seconds: number): { [string]: number }
	local seen: { [string]: number } = {}
	for _ = 1, seconds do
		for _, e in FuelLogic.step(sim, saved, s, 1, half, Fuel) do
			seen[e.kind] = (seen[e.kind] or 0) + 1
		end
	end
	return seen
end

return function(t: any)
	t.describe("Posto de combustível", function()
		-- Entrada em -Z: bomba serve no fundo (z 25) ou do lado, não na entrada.
		local function station(px: number, pz: number): any
			return {
				bay = { i = "fuel_bay", x = 20, z = 20, r = 0 },
				pump = { i = "gas_pump", x = px, z = pz, r = 0 },
				tank = { i = "fuel_tank", x = 30, z = 30, r = 0 },
			}
		end
		t.it("a bomba vale encostada no fundo ou do lado da baia", function()
			for _, at in { { 21, 25 }, { 19, 22 }, { 23, 20 } } do
				t.eq(survey(station(at[1], at[2])).bays.bay, "pump")
			end
			for _, at in { { 21, 19 }, { 23, 25 }, { 21, 26 }, { 24, 22 } } do
				t.eq(survey(station(at[1], at[2])).missing, "pump")
			end
		end)
		t.it("cada bomba atende uma baia e o painel diz o que falta", function()
			local layout = station(23, 22)
			layout.bay2 = { i = "fuel_bay", x = 24, z = 20, r = 0 }
			local s = survey(layout)
			t.eq(s.total, 2)
			t.eq(s.bays.bay, "pump")
			t.eq(s.bays.bay2, nil)
			t.eq(s.capacity, Fuel.TANKS.fuel_tank)
			t.eq(survey(station(23, 22), { bay = true }).missing, "access")
			layout.tank = nil
			t.eq(survey(layout).missing, "tank")
			t.eq(survey({}).missing, "bay")
		end)
		t.it("a baia não conta como vaga, e o cliente comum não para nela", function()
			t.eq(SpotLogic.isSpot("fuel_bay"), false)
			local layout: any = {
				a = { i = "road_6", x = 48, z = 0, f = 0, r = 0 },
				b = { i = "road_6", x = 48, z = 6, f = 0, r = 0 },
				bay = { i = "fuel_bay", x = 49, z = 3, f = 0, r = 0 },
			}
			t.eq(Parking.survey(layout, Catalog, Build, 100).bay.ok, true)
			t.eq(Parking.find(layout, Catalog, Build, 100, {}), nil)
			t.truthy(Parking.find(layout, Catalog, Build, 100, {}, "bay"))
		end)
		t.it("o carro chega, abastece, paga e sai; litro e dinheiro batem", function()
			local s = survey(station(23, 22))
			local saved, sim = FuelLogic.new(), FuelLogic.newSim()
			saved.l = 200
			local seen = run(sim, saved, s, 200)
			t.truthy(saved.n >= 2)
			t.eq(seen.fill, seen.pay)
			t.eq(saved.r, (200 - saved.l) * Fuel.PRICE)
			t.truthy(saved.c < saved.r)
			t.truthy(seen.leave >= saved.n)
			t.truthy(FuelLogic.isValid(saved))
		end)
		t.it("sem combustível ou sem baia ninguém entra, e nada fica negativo", function()
			local s = survey(station(23, 22))
			local saved, sim = FuelLogic.new(), FuelLogic.newSim()
			t.eq(next(run(sim, saved, s, 300)), nil)
			saved.l = 35
			run(sim, saved, s, 900)
			t.truthy(saved.l >= 0 and saved.l < Fuel.MIN_LITERS)
		end)
		t.it("tirar a baia no meio do abastecimento não cobra nem gasta", function()
			local s = survey(station(23, 22))
			local saved, sim = FuelLogic.new(), FuelLogic.newSim()
			saved.l = 500
			while #sim.cars == 0 or sim.cars[1].state ~= "fill" do
				FuelLogic.step(sim, saved, s, 1, half, Fuel)
			end
			local events = FuelLogic.step(sim, saved, survey({}), 1, half, Fuel)
			t.eq(events[1].kind, "gone")
			t.eq(saved.l, 500)
			t.eq(saved.r, 0)
			t.eq(#sim.cars, 0)
		end)
		t.it("tanque esvaziado por fora no meio: sai sem pagar, nada negativo", function()
			local s = survey(station(23, 22))
			local saved, sim = FuelLogic.new(), FuelLogic.newSim()
			saved.l = 500
			while #sim.cars == 0 or sim.cars[1].state ~= "fill" do
				FuelLogic.step(sim, saved, s, 1, half, Fuel)
			end
			saved.l = 0
			local seen = run(sim, saved, s, 60)
			t.eq(seen.sale, nil)
			t.eq(seen.leave, 1)
			t.eq(saved.l, 0)
			t.eq(saved.n, 0)
		end)
		t.it("pedido: cabe no tanque, chega na hora e tem lucro na venda", function()
			local saved = FuelLogic.new()
			t.eq(FuelLogic.refuse(nil, 123, 1000, Fuel), "size")
			t.eq(FuelLogic.refuse(nil, 250, 0, Fuel), "tank")
			t.eq(FuelLogic.refuse(saved, 1000, 1000, Fuel), nil)
			FuelLogic.order(saved, 500, 100, Fuel)
			t.eq(FuelLogic.refuse(saved, 1000, 1000, Fuel), "full")
			t.eq(FuelLogic.deliver(saved, 101), 0)
			t.eq(FuelLogic.deliver(saved, 100 + Fuel.DELIVERY_SECONDS), 500)
			t.eq(saved.l, 500)
			t.eq(#saved.due, 0)
			for _, l in Fuel.ORDERS do
				t.truthy(FuelLogic.cost(l, Fuel) < l * Fuel.PRICE)
			end
		end)
		t.it("cada baia a mais rende menos que a anterior", function()
			local one, two, three =
				FuelLogic.demand(1, Fuel), FuelLogic.demand(2, Fuel), FuelLogic.demand(3, Fuel)
			t.truthy(two > one and two - one < one)
			t.truthy(three - two < two - one)
		end)
		t.it("perfil sem posto vale; número inventado não", function()
			t.truthy(FuelLogic.isValid(nil))
			t.truthy(not FuelLogic.isValid({ l = -1, due = {}, n = 0, r = 0, c = 0 }))
			t.truthy(not FuelLogic.isValid({ l = 1, due = { { at = 1 } }, n = 0, r = 0, c = 0 }))
		end)
	end)
end
