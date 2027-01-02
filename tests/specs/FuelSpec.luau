--!strict
local Catalog = require("../../src/shared/Config/Catalog")
local Fuel = require("../../src/shared/Config/Fuel")
local Infra = require("../../src/shared/Config/Infra")
local Store = require("../../src/shared/Config/Store")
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
			t.eq(next(FuelLogic.deliver(saved, 101)), nil)
			t.eq(FuelLogic.deliver(saved, 100 + Fuel.DELIVERY_SECONDS).fuel, 500)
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
		t.it("carregador, calibrador e lavagem atendem sem bomba nem tanque", function()
			local layout: any = {
				a = { i = "fuel_bay", x = 20, z = 20, r = 0 },
				ev = { i = "ev_charger", x = 21, z = 25, r = 0 },
				b = { i = "fuel_bay", x = 30, z = 20, r = 0 },
				air = { i = "air_pump", x = 33, z = 22, r = 0 },
				w = { i = "wash_bay", x = 40, z = 20, r = 0 },
				c = { i = "fuel_bay", x = 50, z = 20, r = 0 },
				vac = { i = "car_vacuum", x = 51, z = 25, r = 0 },
			}
			local s = survey(layout)
			t.eq(s.missing, nil)
			t.eq(s.kinds.a, "ev")
			t.eq(s.kinds.b, "air")
			t.eq(s.kinds.w, "wash")
			t.eq(s.kinds.c, "vacuum")
			t.eq(s.store, false)
			layout.sign = { i = "convenience_sign", x = 10, z = 10, r = 0 }
			t.eq(survey(layout).store, true)
			local saved, sim = FuelLogic.new(), FuelLogic.newSim()
			run(sim, saved, s, 1200)
			for kind, service in Fuel.SERVICES do
				local c = (saved.s :: any)[kind]
				t.truthy(c.n >= 3, kind)
				t.truthy(
					c.r >= c.n * service.min * service.price
						and c.r <= c.n * service.max * service.price
				)
			end
			t.eq(saved.n, 0)
			t.truthy(FuelLogic.isValid(saved))
			saved.v = 1.5
			t.truthy(not FuelLogic.isValid(saved))
			saved.v = 3
			t.truthy(FuelLogic.isValid(saved))
			saved.s = { ev = { n = -1, r = 0 } }
			t.truthy(not FuelLogic.isValid(saved))
		end)
		t.it("bomba sem tanque não vende, mas não para os serviços", function()
			local layout = station(23, 22)
			layout.tank = nil
			layout.w = { i = "wash_bay", x = 40, z = 20, r = 0 }
			local s = survey(layout)
			t.eq(s.missing, "tank")
			local saved, sim = FuelLogic.new(), FuelLogic.newSim()
			run(sim, saved, s, 600)
			t.eq(saved.n, 0)
			t.truthy((saved.s :: any).wash.n > 0)
		end)
		t.it("cobertura vale pela parte coberta e o totem de preços uma vez", function()
			local layout = station(21, 25)
			layout.sign = { i = "price_totem", x = 10, z = 10, r = 0 }
			layout.sign2 = { i = "price_totem", x = 12, z = 10, r = 0 }
			t.truthy(math.abs(survey(layout).lure - (1 + Fuel.SIGN_LURE)) < 1e-9)
			layout.roof = { i = "fuel_canopy", x = 19, z = 20, r = 0 }
			t.truthy(math.abs(survey(layout).lure - (1 + Fuel.SIGN_LURE + Fuel.CANOPY_LURE)) < 1e-9)
			layout.w = { i = "wash_bay", x = 40, z = 20, r = 0 }
			t.truthy(
				math.abs(survey(layout).lure - (1 + Fuel.SIGN_LURE + Fuel.CANOPY_LURE / 2)) < 1e-9
			)
		end)
		t.it("o frentista paga o próprio salário até com uma baia só", function()
			local s = survey(station(23, 22))
			local function profit(boost: number, attended: boolean): number
				local saved, sim = FuelLogic.new(), FuelLogic.newSim()
				local minutes = 300
				for _ = 1, minutes * 60 do
					saved.l = 1000
					for _, e in FuelLogic.step(sim, saved, s, 1, half, Fuel, boost, attended) do
						if e.kind == "arrive" then
							FuelLogic.setDrive(sim, e.id, 11)
						end
					end
				end
				return (saved.r - saved.c) / minutes
			end
			for _, boost in { 0.92, 1.3, 2 } do
				local gain = profit(boost, true) - profit(boost, false)
				t.truthy(gain >= Store.STAFF.attendant.salary, `{boost}: {gain}`)
			end
		end)
		t.it("etanol e diesel: tanque, pedido e conta próprios, nas mesmas baias", function()
			local layout = station(23, 22)
			layout.eth = { i = "ethanol_tank", x = 30, z = 40, r = 0 }
			layout.die = { i = "diesel_tank", x = 30, z = 50, r = 0 }
			local s = survey(layout)
			t.eq(s.tanks.fuel, 1000)
			t.eq(s.tanks.ethanol, 1000)
			t.eq(s.capacity, 3000)
			local saved, sim = FuelLogic.new(), FuelLogic.newSim()
			t.eq(FuelLogic.refuse(saved, 250, 0, Fuel, "diesel"), "tank")
			t.eq(FuelLogic.refuse(saved, 1000, 1000, Fuel, "diesel"), nil)
			FuelLogic.order(saved, 1000, 0, Fuel, "diesel")
			FuelLogic.order(saved, 500, 0, Fuel, "ethanol")
			t.truthy(FuelLogic.isValid(saved))
			-- O que está a caminho de um não ocupa o tanque do outro.
			t.eq(FuelLogic.refuse(saved, 1000, 1000, Fuel, "fuel"), nil)
			t.eq(FuelLogic.refuse(saved, 250, 1000, Fuel, "diesel"), "full")
			local landed = FuelLogic.deliver(saved, Fuel.DELIVERY_SECONDS)
			t.eq(landed.diesel, 1000)
			t.eq(landed.ethanol, 500)
			t.eq(saved.l, 0)
			run(sim, saved, s, 1800)
			t.eq(saved.n, 0) -- sem gasolina, ninguém pede gasolina
			for kind, start in { ethanol = 500, diesel = 1000 } do
				local tank = FuelLogic.tank(saved, kind)
				t.truthy(tank.n >= 2 and tank.l >= 0, kind)
				t.eq(tank.r, (start - tank.l) * Fuel.TYPES[kind].price)
				t.truthy(tank.c < tank.r)
			end
			t.truthy(FuelLogic.isValid(saved))
			saved.t = { diesel = { l = -5, n = 0, r = 0, c = 0 } }
			t.truthy(not FuelLogic.isValid(saved))
		end)
		t.it("gerente pede o tipo mais vazio, cabe no tanque e respeita a reserva", function()
			local saved = FuelLogic.new()
			local tanks = { fuel = 1000, diesel = 1000 }
			saved.l = 300
			local liters, kind = FuelLogic.restock(saved, tanks, 50_000, Fuel)
			t.eq(kind, "diesel")
			t.eq(liters, 1000)
			FuelLogic.order(saved, 1000, 0, Fuel, "diesel")
			liters, kind = FuelLogic.restock(saved, tanks, 50_000, Fuel)
			t.eq(kind, "fuel")
			t.eq(liters, 500)
			-- Saldo curto: pedido menor; sem folga, nenhum.
			liters = FuelLogic.restock(saved, tanks, 2500, Fuel)
			t.eq(liters, 250)
			t.eq(FuelLogic.restock(saved, tanks, 2349, Fuel), nil)
			saved.l = 350
			t.eq(FuelLogic.restock(saved, tanks, 50_000, Fuel), nil)
		end)
		t.it("dois carros nunca vão para a mesma baia", function()
			local layout = station(23, 22)
			layout.eth = { i = "ethanol_tank", x = 30, z = 40, r = 0 }
			layout.die = { i = "diesel_tank", x = 30, z = 50, r = 0 }
			local s = survey(layout)
			local saved, sim = FuelLogic.new(), FuelLogic.newSim()
			for _ = 1, 1800 do
				for kind in s.tanks do
					FuelLogic.tank(saved, kind, true).l = 1000
				end
				FuelLogic.step(sim, saved, s, 1, half, Fuel, 2)
				t.truthy(#sim.cars <= 1)
			end
			for _, kind in Fuel.TYPE_ORDER do
				t.truthy(FuelLogic.tank(saved, kind).n >= 5, kind)
			end
		end)
		t.it("perfil sem posto vale; número inventado não", function()
			t.truthy(FuelLogic.isValid(nil))
			t.truthy(not FuelLogic.isValid({ l = -1, due = {}, n = 0, r = 0, c = 0 }))
			t.truthy(not FuelLogic.isValid({ l = 1, due = { { at = 1 } }, n = 0, r = 0, c = 0 }))
		end)
	end)
end
