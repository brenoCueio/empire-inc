--!strict
local Access = require("../../src/shared/Logic/Access")
local AccessNeeds = require("../../src/shared/Config/AccessNeeds")
local Build = require("../../src/shared/Logic/BuildLogic")
local Catalog = require("../../src/shared/Config/Catalog")
local DemoMall = require("../../src/shared/Config/DemoMall")
local Products = require("../../src/shared/Config/Products")
local Store = require("../../src/shared/Config/Store")
local Strings = require("../../src/shared/Localization/Strings")

local DEPS = { catalog = Catalog, build = Build, size = 100 }

return function(t)
	-- Sala fechada de 10 × 10 (x 40..49, z 20..29), porta no lado da rua.
	local function room(f: number?)
		local layout: { [string]: any } = {}
		for n = 0, 9 do
			layout[`s{n}`] = { i = "wall", x = 40 + n, z = 20, f = f, r = 0 }
			layout[`n{n}`] = { i = "wall", x = 40 + n, z = 29, f = f, r = 2 }
			layout[`w{n}`] = { i = "wall", x = 40, z = 20 + n, f = f, r = 3 }
			layout[`e{n}`] = { i = "wall", x = 49, z = 20 + n, f = f, r = 1 }
		end
		layout.s5 = { i = "wall_door", x = 45, z = 20, f = f, r = 0 }
		return layout
	end
	local function of(state, pid)
		for _, issue in state.issues do
			if issue.pid == pid then
				return issue
			end
		end
		return nil
	end
	local function run(layout, state)
		local s = state or Access.new()
		Access.update(s, layout, DEPS)
		return s
	end

	t.describe("Acesso dos objetos", function()
		t.it("loja com porta funciona; sem a única porta tudo para e volta sozinho", function()
			local layout = room()
			layout.shelf = { i = "shelf", x = 42, z = 24, r = 0 }
			layout.till = { i = "checkout", x = 45, z = 24, r = 0 }
			local s = run(layout)
			t.eq(#s.issues, 0)
			layout.s5 = { i = "wall", x = 45, z = 20, r = 0 }
			run(layout, s)
			t.eq(of(s, "shelf").reason, "path")
			t.eq(of(s, "till").reason, "path")
			t.truthy(Access.inoperative(s).shelf)
			-- Janela não é passagem; vão é.
			layout.s5 = { i = "wall_window", x = 45, z = 20, r = 0 }
			t.truthy(of(run(layout, s), "shelf"))
			layout.s5 = { i = "wall_arch", x = 45, z = 20, r = 0 }
			t.eq(#run(layout, s).issues, 0)
			t.eq(next(Access.inoperative(s)), nil)
			-- Cancela deixa passar a pé; mureta de garagem, não.
			for x = 45, 47 do
				layout[`s{x - 40}`] = nil
			end
			layout.gate = { i = "parking_gate", x = 45, z = 20, r = 0 }
			t.eq(#run(layout, s).issues, 0)
			layout.gate = { i = "parking_parapet", x = 45, z = 20, r = 0 }
			t.eq(of(run(layout, s), "shelf").reason, "path")
		end)
		t.it("caixa cercado por paredes e prateleira bloqueada", function()
			local layout = room()
			layout.till = { i = "checkout", x = 44, z = 24, r = 0 }
			for n = 0, 2 do
				layout[`a{n}`] = { i = "wall_glass", x = 44 + n, z = 24, r = 2 }
			end
			layout.shelf = { i = "shelf", x = 42, z = 27, r = 0 }
			layout.box = { i = "pallet_rack", x = 41, z = 28, r = 2 }
			local s = run(layout)
			t.eq(of(s, "till").reason, "blocked")
			t.eq(of(s, "till").role, "queue")
			t.truthy(string.find(of(s, "till").hit, "^a%d$"))
			t.eq(of(s, "shelf").reason, "blocked")
			t.eq(of(s, "shelf").hit, "box")
			layout.box = nil
			t.eq(of(run(layout, s), "shelf"), nil)
		end)
		t.it("balcão encostado na parede só avisa", function()
			local layout = room()
			layout.till = { i = "counter", x = 43, z = 20, r = 0 }
			local s = run(layout)
			t.eq(of(s, "till").role, "operator")
			t.eq(of(s, "till").stop, false)
			t.eq(next(Access.inoperative(s)), nil)
		end)
		t.it("andar de cima precisa de escada com as duas pontas livres", function()
			local layout: { [string]: any } = {}
			for x = 40, 49 do
				for z = 20, 29 do
					-- Buraco da escada (x 44..45, z 22..25).
					if not (x >= 44 and x <= 45 and z >= 22 and z <= 25) then
						layout[`f{x}_{z}`] = { i = "floor_wood", x = x, z = z, f = 1, r = 0 }
					end
				end
			end
			layout.shelf = { i = "shelf", x = 47, z = 27, f = 1, r = 2 }
			local s = run(layout)
			t.eq(of(s, "shelf").reason, "floor")
			layout.up = { i = "stairs", x = 44, z = 22, f = 0, r = 0 }
			t.eq(of(run(layout, s), "shelf"), nil)
			-- Só degraus: um aviso por andar, sem parar nada; elevador resolve.
			t.eq(#s.issues, 1)
			t.eq(of(s, "up").reason, "steps")
			t.eq(next(Access.inoperative(s)), nil)
			for x = 40, 41 do
				for z = 20, 21 do
					layout[`f{x}_{z}`] = nil
				end
			end
			layout.lift = { i = "elevator", x = 40, z = 20, f = 0, r = 0 }
			t.eq(#run(layout, s).issues, 0)
			t.truthy(s.stepFree[1])
			layout.lift = nil
			-- Chegada da escada tapada.
			layout.c1 = { i = "column_square", x = 44, z = 21, f = 1, r = 0 }
			layout.c2 = { i = "column_square", x = 45, z = 21, f = 1, r = 0 }
			t.eq(of(run(layout, s), "shelf").reason, "floor")
		end)
		t.it("subsolo: precisa de escada, e o vão fecha a passagem no térreo", function()
			local layout: { [string]: any } = {}
			for x = 40, 49 do
				for z = 20, 29 do
					layout[`f{x}_{z}`] = { i = "floor_wood", x = x, z = z, f = -1, r = 0 }
				end
			end
			layout.shelf = { i = "shelf", x = 47, z = 27, f = -1, r = 2 }
			local s = run(layout)
			t.eq(of(s, "shelf").reason, "floor")
			layout.down = { i = "stairs", x = 44, z = 22, f = -1, r = 0 }
			t.eq(of(run(layout, s), "shelf"), nil)
			t.falsy(Access.free(s.floors[0], 100, 0, 44, 23))
			layout.down = nil
			t.eq(of(run(layout, s), "shelf").reason, "floor")
			t.truthy(Access.free(s.floors[0], 100, 0, 44, 23))
		end)
		t.it("a equipe passa pela porta de doca; o cliente, não", function()
			local layout = room()
			for n = 4, 6 do
				layout[`s{n}`] = nil
			end
			layout.dock = { i = "dock_door", x = 44, z = 20, r = 0 }
			layout.rack = { i = "pallet_rack", x = 44, z = 27, r = 2 }
			layout.shelf = { i = "shelf", x = 41, z = 24, r = 0 }
			local s = run(layout)
			t.eq(of(s, "rack"), nil)
			t.eq(of(s, "dock"), nil)
			t.eq(of(s, "shelf").reason, "path")
		end)
		t.it("vaga sem rua entra no diagnóstico", function()
			local layout = {
				p = { i = "asphalt_dark_lot", x = 60, z = 30, r = 0 },
				a = { i = "road_6", x = 60, z = 27, r = 0 },
				v = { i = "parking_spot", x = 60, z = 30, r = 0 },
			}
			local s = run(layout)
			t.eq(of(s, "v").reason, "disconnected")
			t.eq(#Access.useCells(DEPS, layout.v, "vehicle"), 9)
		end)
		t.it("refaz só o andar que mudou, e o resultado é o mesmo de uma conta nova", function()
			local layout = {}
			for n, e in DemoMall.entries() do
				layout[`p{n}`] = e
			end
			local s = run(layout)
			t.truthy(s.rebuilt >= 3)
			t.falsy(Access.update(s, layout, DEPS))
			layout.x = { i = "pallet_rack", x = 45, z = 30, f = 1, r = 0 }
			t.truthy(Access.update(s, layout, DEPS))
			t.eq(s.rebuilt, 1)
			local fresh = run(layout)
			t.eq(#s.issues, #fresh.issues)
			for n, issue in fresh.issues do
				t.eq(s.issues[n].pid, issue.pid)
				t.eq(s.issues[n].reason, issue.reason)
			end
			layout.x = nil
			Access.update(s, layout, DEPS)
			t.eq(of(s, "x"), nil)
		end)
		t.it("mudança no meio do cálculo é vista na conferência seguinte", function()
			local layout = room()
			layout.shelf = { i = "shelf", x = 42, z = 24, r = 0 }
			local s = Access.new()
			local done = false
			Access.update(s, layout, DEPS, function()
				if not done then
					done = true
					layout.s5 = nil
					layout.s5b = { i = "wall", x = 45, z = 20, r = 0 }
				end
			end)
			t.eq(#s.issues, 0)
			t.eq(of(run(layout, s), "shelf").reason, "path")
		end)
	end)

	t.describe("Regras de acesso", function()
		t.it(
			"cobre todo expositor, caixa, estação e depósito, e só itens que existem",
			function()
				for _, list in { Store.DISPLAYS, Store.CHECKOUTS, Store.STATIONS, Products.STORAGE } do
					for id in list :: any do
						t.truthy(AccessNeeds.ITEMS[id], id)
					end
				end
				for id in AccessNeeds.ITEMS do
					t.truthy(Catalog.get(id), id)
				end
				for id in AccessNeeds.WALK_UNDER do
					t.truthy(Catalog.get(id), id)
				end
			end
		)
		t.it("todo motivo tem explicação e solução nos dois idiomas", function()
			local reasons = { "blocked", "path", "floor", "ground", "maneuver", "obstacle" }
			for _, more in { "disconnected", "noexit", "ramp" } do
				table.insert(reasons, more)
			end
			for _, tab in Strings.TABLES do
				for _, reason in reasons do
					t.truthy(tab["diag.why." .. reason], reason)
					t.truthy(tab["diag.fix." .. reason], reason)
				end
				for _, needs in AccessNeeds.ITEMS do
					for _, need in needs do
						t.truthy(tab["diag.group." .. need.role], need.role)
					end
				end
				t.truthy(tab["diag.group.vehicle"])
				t.truthy(tab["diag.fix.edge"])
			end
		end)
	end)
end
