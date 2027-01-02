local RouteJoin = require("../../src/shared/Logic/RouteJoin")

local function p(x: number, z: number): any
	return { X = x, Y = 0, Z = z }
end

return function(t)
	t.describe("RouteJoin (do posto para a loja)", function()
		t.it("emenda no primeiro ponto comum, sem ir até a avenida", function()
			-- Baia no fundo de um ramal; a vaga fica em outro, mais para dentro.
			local exit = { p(20, 0), p(10, 0), p(0, 0), p(0, -10), p(0, -20) }
			local entry = { p(0, -20), p(0, -10), p(0, 0), p(0, 10), p(-10, 10) }
			local path, reverse = RouteJoin.join(exit, entry)
			t.eq(reverse, 2)
			t.eq(#path, 5)
			t.eq(path[4].Z, 10)
			t.eq(path[5].X, -10)
		end)
		t.it("vaga mais perto da rua: desce até o encontro e entra", function()
			local exit = { p(20, 0), p(0, 0), p(0, -10), p(0, -20) }
			local entry = { p(0, -20), p(0, -10), p(-10, -10) }
			local path = RouteJoin.join(exit, entry)
			t.eq(#path, 4)
			t.eq(path[3].Z, -10)
			t.eq(path[4].X, -10)
		end)
		t.it("sem ponto comum, passa por um e depois pelo outro", function()
			local path = RouteJoin.join({ p(0, 0), p(5, 0) }, { p(50, 50), p(60, 50) })
			t.eq(#path, 4)
		end)
	end)
end
