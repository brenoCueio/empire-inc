--!strict
local CrowdPath = require("../../src/shared/Logic/CrowdPath")

return function(t: any)
	t.describe("CrowdPath (trajeto do cliente desenhado no aparelho)", function()
		t.it("codifica e decodifica com precisão de décimo", function()
			local pts = { { x = 1.04, y = -2, z = 3.55 }, { x = -10.26, y = 0, z = 7 } }
			local back = CrowdPath.decode(CrowdPath.encode(pts))
			t.eq(#back, 2)
			t.truthy(math.abs(back[1].x - 1.0) < 1e-6)
			t.truthy(math.abs(back[1].z - 3.6) < 1e-6 or math.abs(back[1].z - 3.5) < 1e-6)
			t.truthy(math.abs(back[2].x + 10.3) < 1e-6)
			t.eq(#CrowdPath.decode(nil), 0)
			t.eq(#CrowdPath.decode("lixo;1,2"), 0)
		end)
		t.it("caminho longo guarda o último ponto", function()
			local pts = {}
			for i = 1, 100 do
				table.insert(pts, { x = i, y = 0, z = 0 })
			end
			local back = CrowdPath.decode(CrowdPath.encode(pts))
			t.eq(#back, CrowdPath.MAX_POINTS)
			t.eq(back[#back].x, 100)
		end)
		t.it("posição ao longo do caminho, direção e fim", function()
			local pts =
				{ { x = 0, y = 0, z = 0 }, { x = 10, y = 0, z = 0 }, { x = 10, y = 0, z = 10 } }
			t.eq(CrowdPath.length(pts), 20)
			t.eq(CrowdPath.duration(pts, 5), 4)
			local x, _, z, dx, dz, moving = CrowdPath.at(pts, 5, 1)
			t.eq(x, 5)
			t.eq(z, 0)
			t.eq(dx, 1)
			t.eq(dz, 0)
			t.truthy(moving)
			x, _, z, dx, dz, moving = CrowdPath.at(pts, 5, 3)
			t.eq(x, 10)
			t.eq(z, 5)
			t.eq(dz, 1)
			t.truthy(moving)
			x, _, z, _, _, moving = CrowdPath.at(pts, 5, 99)
			t.eq(x, 10)
			t.eq(z, 10)
			t.truthy(not moving)
			x = CrowdPath.at(pts, 5, -3)
			t.eq(x, 0)
		end)
	end)
end
