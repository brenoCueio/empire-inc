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

		local function cityRoutes()
			local routes = {}
			for _, road in City.ROADS do
				table.insert(routes, TrafficLogic.route(City.roadPath(road)))
			end
			return routes
		end

		t.it("cruzamentos da cidade: as pontas em T viram semáforo", function()
			local list = TrafficLogic.crossings(cityRoutes())
			-- Rua das Montanhas sai da Av. Central Norte; Rua do Porto, da Central Sul.
			t.truthy(#list >= 2, tostring(#list))
			local x = TrafficLogic.crossings({
				TrafficLogic.route({ { -500, 0 }, { 500, 0 } }),
				TrafficLogic.route({ { 0, -500 }, { 0, 500 } }),
			})
			t.eq(#x, 1)
			t.truthy(math.abs(x[1].s[1] - 500) < 1 and math.abs(x[1].s[2] - 500) < 1)
		end)

		t.it("semáforo: nunca verde ou amarelo para as duas avenidas", function()
			for _, c in TrafficLogic.crossings(cityRoutes()) do
				for time = 0, 64, 0.25 do
					local a = TrafficLogic.signal(c, 1, time)
					local b = TrafficLogic.signal(c, 2, time)
					t.truthy(a == "red" or b == "red", `{c.id} {time} {a} {b}`)
				end
			end
		end)

		local function simulate(routes, seconds: number, startTime: number)
			local sim = TrafficLogic.newSim(routes, startTime)
			local dt = 0.1
			local bad: { string } = {}
			local moved: { [any]: number } = {}
			for _, car in sim.cars do
				moved[car] = 0
			end
			for step = 1, math.floor(seconds / dt) do
				local time = startTime + step * dt
				local before: { [any]: number } = {}
				for _, car in sim.cars do
					before[car] = car.u
				end
				TrafficLogic.stepCars(sim, time, dt)
				for r, route in sim.routes do
					local loop = route.length * 2
					local list = sim.byRoute[r]
					for i, car in list do
						local d = (car.u - before[car]) % loop
						moved[car] += d
						-- Passou a faixa de retenção no vermelho?
						for _, g in sim.gates[r] do
							local stopU = g.u - TrafficLogic.BOX - TrafficLogic.CAR / 2
							local was = (stopU - before[car]) % loop
							if d > 0 and was > 0 and was < d - 1e-6 then
								local light =
									TrafficLogic.signal(sim.crossings[g.crossing], g.side, time)
								if light == "red" then
									table.insert(bad, `vermelho r{r} {time}`)
								end
							end
						end
						if #list > 1 then
							local leader = list[i % #list + 1]
							if (leader.u - car.u) % loop < TrafficLogic.GAP - 0.5 then
								table.insert(bad, `colado r{r} {time}`)
							end
						end
					end
				end
				-- As duas avenidas nunca dentro do mesmo cruzamento (depois de 8 s:
				-- a partida pelo relógio pode pôr um carro já dentro).
				for _, c in if step * dt > 8 then sim.crossings else {} do
					local inside = { false, false }
					for side = 1, 2 do
						local r = c.routes[side]
						for _, g in sim.gates[r] do
							if g.crossing == c.id then
								for _, car in sim.byRoute[r] do
									if TrafficLogic.inBox(sim.routes[r], car.u, g.u) then
										inside[side] = true
									end
								end
							end
						end
					end
					if inside[1] and inside[2] then
						table.insert(bad, `batida no cruzamento {c.id} {time}`)
					end
				end
				if #bad > 0 then
					break
				end
			end
			return sim, bad, moved
		end

		t.it("simulação da cidade: para no vermelho, sem batida e sem travar", function()
			for _, start in { 0, 1234.5, 98765 } do
				local sim, bad, moved = simulate(cityRoutes(), 600, start)
				t.eq(table.concat(bad, ", "), "")
				for _, car in sim.cars do
					-- 10 min: anda bem mais da metade do que andaria sem semáforo.
					t.truthy(moved[car] > TrafficLogic.SPEED * 600 * 0.6, tostring(moved[car]))
				end
			end
		end)

		t.it("cruzamento em X cheio de carros: fila sem batida", function()
			local routes = {
				TrafficLogic.route({ { -400, 0 }, { 400, 0 } }),
				TrafficLogic.route({ { 0, -400 }, { 0, 400 } }),
			}
			local old = TrafficLogic.PER_STUDS
			TrafficLogic.PER_STUDS = 60 -- 26 carros por avenida
			local sim, bad, moved = simulate(routes, 300, 7)
			TrafficLogic.PER_STUDS = old
			t.eq(table.concat(bad, ", "), "")
			for _, car in sim.cars do
				t.truthy(moved[car] > 400, tostring(moved[car]))
			end
		end)
	end)
end
