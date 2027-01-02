--!strict
-- Passos da retirada e caminho pelas ruas (V50).
local City = require("../../src/shared/Config/City")
local Vehicles = require("../../src/shared/Config/Vehicles")
local PickupGuide = require("../../src/shared/Logic/PickupGuide")
local RoadRoute = require("../../src/shared/Logic/RoadRoute")

return function(t)
	t.describe("PickupGuide (passos da retirada)", function()
		local function step(change: { [string]: any }): string?
			local now: any = {
				waiting = 14,
				cargo = 0,
				capacity = 12,
				spawned = true,
				seated = true,
				nearDC = false,
				nearDock = false,
			}
			for k, v in change do
				now[k] = v
			end
			return PickupGuide.step(now)
		end
		t.it("viagem completa, com segunda viagem quando não cabe tudo", function()
			t.eq(step({ spawned = false, seated = false }), "call")
			t.eq(step({ seated = false }), "board")
			t.eq(step({}), "drive")
			t.eq(step({ nearDC = true }), "load")
			t.eq(step({ nearDC = true, seated = false }), "load")
			t.eq(step({ nearDC = true, waiting = 2, cargo = 12 }), "return")
			t.eq(step({ waiting = 2, cargo = 12 }), "return")
			t.eq(step({ waiting = 2, cargo = 12, nearDock = true }), "unload")
			t.eq(step({ waiting = 2, nearDock = true }), "drive")
			t.eq(step({ waiting = 0, cargo = 2 }), "return")
			t.eq(step({ waiting = 0, cargo = 0 }), nil)
		end)
	end)

	t.describe("RoadRoute (caminho pelas ruas)", function()
		local paths = {}
		for _, road in City.ROADS do
			table.insert(paths, City.roadPath(road))
		end
		local net = RoadRoute.network(paths, 150)
		local to = { Vehicles.LOADING.x, Vehicles.LOADING.z }

		t.it("todo terreno chega ao fornecedor pelas ruas", function()
			for _, terr in City.territories() do
				local x, z = City.entrance(terr)
				local path = RoadRoute.find(net, { x, z }, to)
				t.truthy(#path >= 4, `{terr.id}: {#path} pontos`)
				-- Fora das pontas, o caminho anda em cima da rua ou da praça.
				for i = 2, #path - 1 do
					local _, off = City.nearestRoad(path[i][1], path[i][2])
					local ring = math.abs(math.sqrt(path[i][1] ^ 2 + path[i][2] ^ 2) - 150) < 5
					t.truthy(off < 5 or ring, `{terr.id} ponto {i} a {off} da rua`)
				end
				for i = 3, #path - 2 do
					local dx = path[i][1] - path[i - 1][1]
					local dz = path[i][2] - path[i - 1][2]
					t.truthy(dx * dx + dz * dz < 120 * 120, `{terr.id}: salto no trecho {i}`)
				end
			end
		end)

		t.it("quanto falta diminui e o desvio aparece", function()
			local path = { { 0, 0 }, { 100, 0 }, { 100, 100 } }
			local left, off, ahead = RoadRoute.progress(path, { 0, 0 }, 40)
			t.eq(left, 200)
			t.eq(off, 0)
			t.eq(ahead[1], 40)
			left = RoadRoute.progress(path, { 100, 50 }, 40)
			t.eq(left, 50)
			local _, far = RoadRoute.progress(path, { 50, 90 }, 40)
			t.eq(far, 50)
		end)

		t.it("caminhão sai do fornecedor e chega no prazo", function()
			local path = { { 0, 0 }, { 1000, 0 } }
			local x, _, _, _, moving = RoadRoute.vehicleAt(path, 300, 300, false, 50)
			t.truthy(x < 1 and not moving, "carregando no começo")
			x = RoadRoute.vehicleAt(path, 10, 300, false, 50)
			t.eq(math.floor(x + 0.5), 500)
			x = RoadRoute.vehicleAt(path, 0, 300, false, 50)
			t.eq(math.floor(x + 0.5), 1000)
			-- Motorista: vai buscar e volta dentro da viagem.
			x = RoadRoute.vehicleAt(path, 110, 110, true, 50)
			t.eq(math.floor(x + 0.5), 1000)
			x = RoadRoute.vehicleAt(path, 55, 110, true, 50)
			t.eq(math.floor(x + 0.5), 0)
		end)
	end)
end
