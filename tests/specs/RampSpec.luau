--!strict
local Access = require("../../src/shared/Logic/Access")
local Build = require("../../src/shared/Logic/BuildLogic")
local Catalog = require("../../src/shared/Config/Catalog")
local Estate = require("../../src/shared/Config/Estate")
local Infra = require("../../src/shared/Config/Infra")
local Parking = require("../../src/shared/Logic/Parking")
local RampPath = require("../../src/shared/Logic/RampPath")
local Ramps = require("../../src/shared/Config/Ramps")

local N = 100
local CELL = Estate.CELL

return function(t)
	local function pave(layout, name, f, x0, z0, x1, z1)
		for x = x0, x1 do
			for z = z0, z1 do
				layout[`{name}{x}_{z}`] = { i = "road_1", x = x, z = z, f = f, r = 0 }
			end
		end
	end
	local function survey(layout)
		return Parking.survey(layout, Catalog, Build, N)
	end
	-- Pátio de asfalto no térreo e nos andares de cima, com a rampa no meio e
	-- uma vaga em cada andar alto. Rampas em x 45.., z 20.. (giro r).
	local function garage(id: string, r: number, levels: number)
		local item = Catalog.get(id) :: any
		local w, d = Build.footprint(item, r)
		local layout: { [string]: any } = {}
		pave(layout, "drive", 0, 47, 0, 52, 11)
		for f = 0, levels do
			local at = 40 + ((f - 1) % 2) * 20 -- alterna o lado para não sobrepor
			local below = 40 + (f % 2) * 20
			local tiles = {}
			for x = 34, 76 do
				for z = 12, 40 do
					local hole = f > 0 and x >= at and x < at + w and z >= 20 and z < 20 + d
					if not hole then
						tiles[`{f}_{x}_{z}`] = { i = "road_1", x = x, z = z, f = f, r = 0 }
					end
				end
			end
			for k, e in tiles do
				layout[k] = e
			end
			if f < levels then
				layout[`ramp{f}`] = { i = id, x = below, z = 20, f = f, r = r }
			end
			if f > 0 then
				layout[`v{f}`] = { i = "parking_spot", x = 35, z = 35, f = f, r = 0 }
			end
		end
		return layout
	end

	t.describe("Subsolo (docs/BASEMENT_PLAN.md)", function()
		t.it("a rota já desce para o andar -1 e volta", function()
			-- Só a conta pura: o jogo ainda recusa f negativo ao construir.
			local ramp = Catalog.get("ramp_straight") :: any
			local layout: { [string]: any } = {}
			pave(layout, "drive", 0, 47, 0, 52, 11)
			for x = 34, 76 do
				for z = 12, 40 do
					local hole = x >= 40 and x < 40 + ramp.w and z >= 20 and z < 20 + ramp.d
					if not hole then
						layout[`t{x}_{z}`] = { i = "road_1", x = x, z = z, f = 0, r = 0 }
					end
					layout[`b{x}_{z}`] = { i = "road_1", x = x, z = z, f = -1, r = 0 }
				end
			end
			layout.ramp = { i = "ramp_straight", x = 40, z = 20, f = -1, r = 0 }
			layout.v = { i = "parking_spot", x = 60, z = 35, f = -1, r = 0 }
			local state = survey(layout).v
			t.truthy(state.ok, tostring(state.reason))
			local found = Parking.find(layout, Catalog, Build, N, {})
			t.eq(found.pid, "v")
			t.eq(found.route[#found.route].y, -Infra.FLOOR_HEIGHT)
			layout.ramp = nil
			t.falsy(survey(layout).v.ok)
		end)
	end)

	t.describe("Traçado das rampas", function()
		t.it("sobe um andar inteiro, sem degrau, e cabe na área ocupada", function()
			for id, ramp in Ramps.ITEMS do
				local item = Catalog.get(id) :: any
				t.eq(item.special, "ramp", id)
				t.eq(item.h, Estate.FLOOR_HEIGHT)
				for _, lane in ramp.lanes do
					local s = RampPath.samples(lane)
					t.eq(s[1].h, 0)
					t.truthy(math.abs(s[#s].h - 1) < 1e-6, id)
					for n = 2, #s do
						local run = math.sqrt((s[n].x - s[n - 1].x) ^ 2 + (s[n].z - s[n - 1].z) ^ 2)
						local rise = (s[n].h - s[n - 1].h) * item.h
						t.truthy(rise >= 0 and rise / (run * CELL) < 0.37, `{id}: inclinação`)
						t.truthy(s[n].x > -1e-6 and s[n].x < item.w + 1e-6, id)
						t.truthy(s[n].z > -1e-6 and s[n].z < item.d + 1e-6, id)
					end
				end
			end
			t.eq(Infra.FLOOR_HEIGHT, Estate.FLOOR_HEIGHT)
		end)
		t.it("curva aberta para o carro e altura livre onde a pista cruza por cima", function()
			local car = Infra.VEHICLES.car
			local tightest = car.wheelbase / math.tan(math.rad(car.steer))
			for id, ramp in Ramps.ITEMS do
				for _, lane in ramp.lanes do
					for _, seg in lane.path do
						if seg[1] == "arc" then
							t.truthy(seg[2] * CELL >= tightest, id)
						end
					end
					local s = RampPath.samples(lane)
					for i = 1, #s do
						for j = i + 1, #s do
							local gap = math.sqrt((s[i].x - s[j].x) ^ 2 + (s[i].z - s[j].z) ^ 2)
							local along = (j - i) * Ramps.STEP
							if gap < lane.width and along > lane.width * 2 then
								local free = (s[j].h - s[i].h) * 12 - Ramps.SLAB
								t.truthy(free > 5.5, `{id}: {free} studs de altura livre`)
							end
						end
					end
				end
			end
		end)
	end)

	t.describe("Estacionamento em andares", function()
		t.it("cada rampa leva o carro ao segundo e ao terceiro andar, em todo giro", function()
			for _, id in { "ramp_straight", "ramp_wide", "ramp_truck" } do
				for r = 0, 3 do
					local s = survey(garage(id, r, 2))
					t.truthy(s.v1.ok, `{id} giro {r}: {s.v1.reason}`)
					t.truthy(s.v2.ok, `{id} giro {r}: {s.v2.reason}`)
				end
			end
			for _, id in { "ramp_curve_90", "ramp_curve_180", "ramp_helix" } do
				for r = 0, 3 do
					local s = survey(garage(id, r, 1))
					t.truthy(s.v1.ok, `{id} giro {r}: {s.v1.reason}`)
				end
			end
		end)
		t.it("rota contínua: sem salto de lugar nem de altura", function()
			for _, id in { "ramp_straight", "ramp_wide", "ramp_curve_90", "ramp_helix" } do
				local layout = garage(id, 1, 1)
				local s = survey(layout).v1
				local function smooth(route)
					for n = 2, #route - 1 do
						local a, b = route[n - 1], route[n]
						local run = math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
						local rise = math.abs((a.y or 0) - (b.y or 0))
						t.truthy(run <= 1.6, `{id}: salto de {run} células`)
						t.truthy(rise <= run * CELL * 0.37 + 0.05, `{id}: degrau de {rise}`)
					end
				end
				smooth(s.route)
				t.eq(s.route[1].z, -2)
				t.eq(s.route[#s.route].y, 12)
				if id == "ramp_wide" then
					local back = {}
					for n = #s.exit, 1, -1 do
						table.insert(back, s.exit[n])
					end
					smooth(back)
				else
					t.eq(s.exit, nil)
				end
			end
		end)
		t.it("sem a rampa a vaga para; com ela de volta, funciona de novo", function()
			local layout = garage("ramp_straight", 0, 1)
			local ramp = layout.ramp0
			layout.ramp0 = nil
			t.eq(survey(layout).v1.reason, "disconnected")
			layout.ramp0 = ramp
			t.truthy(survey(layout).v1.ok)
			-- Parede fechando a boca de cima.
			for n = 0, 2 do
				layout[`w{n}`] = { i = "wall", x = 40 + n, z = 20, f = 1, r = 0 }
			end
			t.eq(survey(layout).v1.reason, "disconnected")
			t.truthy(Parking.looseRamps(layout, Catalog, Build, N).ramp0)
		end)
		t.it("mão única: só subida prende o carro; subida e descida resolvem", function()
			local layout = garage("ramp_up", 0, 1)
			t.eq(survey(layout).v1.reason, "noexit")
			for x = 60, 62 do
				for z = 20, 29 do
					layout[`1_{x}_{z}`] = nil
				end
			end
			layout.down = { i = "ramp_down", x = 60, z = 20, f = 0, r = 0 }
			local s = survey(layout).v1
			t.truthy(s.ok, s.reason)
			t.truthy(s.exit)
			t.eq(next(Parking.looseRamps(layout, Catalog, Build, N)), nil)
		end)
		t.it(
			"construção: abre a laje, exige andar liberado e não aceita piso no vão",
			function()
				local top = 1
				local ctx: any = {
					getItem = Catalog.get,
					gridN = N,
					maxFloors = 10,
					maxItems = 5000,
					ownsCell = function()
						return true
					end,
					floorAllowed = function(f)
						return f <= top
					end,
				}
				local layout: any = {}
				t.truthy(Build.validatePlace(layout, ctx, "ramp_straight", 40, 20, 0, 0, 1e9))
				layout.r = { i = "ramp_straight", x = 40, z = 20, f = 0, r = 0, t = 0 }
				local _, err = Build.validatePlace(layout, ctx, "road_1", 41, 25, 1, 0, 1e9)
				t.eq(err, "blocked")
				top = 0
				local _, locked = Build.validatePlace({}, ctx, "ramp_straight", 40, 20, 0, 0, 1e9)
				t.eq(locked, "floor_locked")
			end
		)
		t.it("diagnóstico: rampa solta e vaga alta sem escada", function()
			local deps = { catalog = Catalog, build = Build, size = N }
			local state = Access.new()
			local layout = garage("ramp_straight", 0, 1)
			Access.update(state, layout, deps)
			t.eq(#state.issues, 1)
			t.eq(state.issues[1].reason, "floor")
			t.eq(state.issues[1].stop, false)
			for x = 47, 52 do
				layout[`drive{x}_5`] = nil
			end
			Access.update(state, layout, deps)
			local found = {}
			for _, issue in state.issues do
				found[issue.pid] = issue.reason
			end
			t.eq(found.ramp0, "ramp")
			t.eq(found.v1, "disconnected")
		end)
	end)
end
