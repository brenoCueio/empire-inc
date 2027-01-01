--!strict
local Catalog = require("../../src/shared/Config/Catalog")
local Infra = require("../../src/shared/Config/Infra")
local Ramps = require("../../src/shared/Config/Ramps")
local TiltLogic = require("../../src/shared/Logic/TiltLogic")
local Vehicles = require("../../src/shared/Config/Vehicles")

return function(t: any)
	t.describe("Veículos dirigidos nas rampas", function()
		t.it("o chassi converge para a inclinação da rampa e volta a nivelar", function()
			for _, dir in { { 0, -1 }, { 1, 0 }, { 0.6, 0.8 } } do
				local ux, uy, uz = 0, 1, 0
				local function settle(slope: number)
					for _ = 1, 240 do
						local x, y, z = TiltLogic.rate(ux, uy, uz, dir[1], dir[2], slope)
						local dt = 1 / 60
						-- u += (giro × u) dt, renormalizado.
						local nx, ny, nz =
							ux + (y * uz - z * uy) * dt,
							uy + (z * ux - x * uz) * dt,
							uz + (x * uy - y * ux) * dt
						local n = math.sqrt(nx * nx + ny * ny + nz * nz)
						ux, uy, uz = nx / n, ny / n, nz / n
					end
				end
				settle(0.3)
				-- Subindo de frente, o topo do chassi cai para trás.
				local back = -(ux * dir[1] + uz * dir[2])
				t.truthy(math.abs(back / uy - 0.3) < 0.01, `inclinação {back / uy}`)
				settle(0)
				t.truthy(uy > 0.9999)
			end
		end)
		t.it(
			"sem chão numa ponta nivela; degrau não empina; rampa limita a velocidade",
			function()
				t.eq(TiltLogic.slope(nil, 3, 10), 0)
				t.eq(TiltLogic.slope(12, 0, 10), TiltLogic.MAX_SLOPE)
				t.eq(TiltLogic.limit(60, 0.02), 60)
				t.eq(TiltLogic.limit(60, 0.25), TiltLogic.RAMP_SPEED)
				t.eq(TiltLogic.limit(-60, -0.25), -TiltLogic.RAMP_SPEED)
			end
		)
		t.it("só o caminhão é barrado, e a rampa industrial não tem barra", function()
			for _, v in Vehicles.FLEET do
				t.eq(v.size.h > Infra.HEIGHT_BAR, v.id == "truck", v.id)
			end
			for id, ramp in Ramps.ITEMS do
				t.truthy(Catalog.get(id))
				t.eq(ramp.truck, id == "ramp_truck", id)
			end
		end)
		t.it("cena da rampa: aprova a volta certa e dá nome ao defeito", function()
			local function run(changes: any): any
				local r = { rise = 12, back = 0.1, pitch = 16, roll = 1, rest = 0.5 }
				for k, v in changes do
					(r :: any)[k] = v
				end
				return r
			end
			t.eq(TiltLogic.verdict(run({}), 12, false), "ok")
			t.eq(TiltLogic.verdict(run({ rise = 3 }), 12, false), "stuck")
			t.eq(TiltLogic.verdict(run({ pitch = 2 }), 12, false), "level")
			t.eq(TiltLogic.verdict(run({ roll = 40 }), 12, false), "tipped")
			t.eq(TiltLogic.verdict(run({ back = 9 }), 12, false), "noReturn")
			t.eq(TiltLogic.verdict(run({ rest = 14 }), 12, false), "crooked")
			t.eq(TiltLogic.verdict(run({ rise = 0.4, pitch = 1 }), 12, true), "barOk")
			t.eq(TiltLogic.verdict(run({}), 12, true), "barFail")
		end)
	end)
end
