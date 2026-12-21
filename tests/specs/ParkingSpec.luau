--!strict
local Parking = require("../../src/shared/Logic/Parking")
local Build = require("../../src/shared/Logic/BuildLogic")
local Catalog = require("../../src/shared/Config/Catalog")

return function(t)
	t.describe("Acesso das vagas", function()
		local function find(layout, busy)
			return Parking.find(layout, Catalog, Build, 100, busy or {})
		end
		t.it("vaga direta, ocupada ou invertida", function()
			local layout = { a = { i = "parking_spot", x = 49, z = 0, r = 0 } }
			t.truthy(find(layout))
			t.falsy(find(layout, { a = true }))
			layout.a.r = 2
			t.falsy(find(layout))
		end)
		t.it("rua contínua, bloqueio e vaga lateral", function()
			local layout = {
				a = { i = "parking_spot", x = 52, z = 3, r = 3 },
				b = { i = "road_3", x = 49, z = 0, r = 0 },
				c = { i = "road_3", x = 49, z = 3, r = 0 },
			}
			t.truthy(find(layout))
			layout.d = { i = "shelf", x = 49, z = 2, r = 0 }
			t.falsy(find(layout))
			layout.d = nil
			layout.b = nil
			t.falsy(find(layout))
		end)
	end)
end
