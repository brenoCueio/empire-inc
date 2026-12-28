--!strict
local City = require("../../src/shared/Config/City")
local TrafficLogic = require("../../src/shared/Logic/TrafficLogic")

return function(t: any)
	t.describe("TrafficLogic (trânsito da cidade)", function()
		t.it("carro fica na faixa, a LANE studs do eixo da avenida", function()
			for _, road in City.ROADS do
				local path = City.roadPath(road)
				local route = TrafficLogic.route(path)
				local total = TrafficLogic.count(route)
				for time = 0, 400, 37 do
					for k = 1, total do
						local x, z = TrafficLogic.position(route, k, total, time)
						local d = City.distanceToPath(path, x, z)
						t.truthy(
							d <= TrafficLogic.LANE + 1.5 and d >= TrafficLogic.LANE - 3,
							`{road.id} {d}`
						)
						t.truthy(d < City.ROAD_WIDTH / 2, "dentro da via")
					end
				end
			end
		end)

		t.it("ida e volta em faixas opostas e carros espaçados", function()
			local route = TrafficLogic.route({ { 0, 0 }, { 0, 1000 } })
			local x1, _, _, dz1 = TrafficLogic.position(route, 1, 1, 0)
			local x2, _, _, dz2 = TrafficLogic.position(route, 1, 1, 1000 / TrafficLogic.SPEED + 1)
			t.truthy(dz1 > 0 and dz2 < 0, "inverte o sentido")
			t.truthy(x1 * x2 < 0, "troca de faixa")
			local total = TrafficLogic.count(route)
			t.truthy(total >= 2)
			local gap = route.length * 2 / total
			t.truthy(gap >= TrafficLogic.MIN_GAP, tostring(gap))
		end)
	end)
end
