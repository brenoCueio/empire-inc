--!strict
local Access = require("../../src/shared/Logic/Access")
local AccessNeeds = require("../../src/shared/Config/AccessNeeds")
local AccessRoute = require("../../src/shared/Logic/AccessRoute")
local Build = require("../../src/shared/Logic/BuildLogic")
local Catalog = require("../../src/shared/Config/Catalog")
local DemoMall = require("../../src/shared/Config/DemoMall")

local DEPS = { catalog = Catalog, build = Build, size = 100 }

return function(t)
	local function state(layout)
		local s = Access.new()
		Access.update(s, layout, DEPS)
		return s
	end
	local function find(layout, from, to, who: string?)
		return AccessRoute.find(state(layout), layout, DEPS, from, to, who or "customer")
	end
	local function at(x, z, f: number?)
		return { x = x, z = z, f = f or 0 }
	end
	-- Sala fechada de 10 × 10 (x 40..49, z 20..29), porta em x 45, z 20.
	local function room()
		local layout: { [string]: any } = {}
		for n = 0, 9 do
			layout[`s{n}`] = { i = "wall", x = 40 + n, z = 20, r = 0 }
			layout[`n{n}`] = { i = "wall", x = 40 + n, z = 29, r = 2 }
			layout[`w{n}`] = { i = "wall", x = 40, z = 20 + n, r = 3 }
			layout[`e{n}`] = { i = "wall", x = 49, z = 20 + n, r = 1 }
		end
		layout.s5 = { i = "wall_door", x = 45, z = 20, r = 0 }
		return layout
	end
	-- Nenhum trecho entra em objeto nem atravessa parede (passo de 0,05).
	local function valid(layout, s, from, points, who)
		local x, z = from.x + 0.5, from.z + 0.5
		for _, p in points do
			if not p.stairs then
				local px, pz = math.floor(x), math.floor(z)
				local n = math.ceil(math.max(math.abs(p.x - x), math.abs(p.z - z)) / 0.05)
				for k = 1, n do
					local cx = math.floor(x + (p.x - x) * k / n)
					local cz = math.floor(z + (p.z - z) * k / n)
					if not Access.free(s.floors[p.f], 100, p.f, cx, cz) then
						return `objeto em ({cx},{cz},{p.f})`
					end
					if cx ~= px or cz ~= pz then
						local pid = Access.wall(s.floors[p.f], 100, px, pz, cx - px, cz - pz)
						if pid and not (who == "staff" and layout[pid].i == "dock_door") then
							return `parede {pid} em ({px},{pz},{p.f})`
						end
					end
					px, pz = cx, cz
				end
			end
			x, z = p.x, p.z
		end
		return nil
	end

	t.describe("Rota a pé pela planta", function()
		t.it("entra pela porta; sem porta não há caminho", function()
			local layout = room()
			local s = state(layout)
			local from = at(41, 10)
			local points = AccessRoute.find(s, layout, DEPS, from, at(41, 25), "customer") :: any
			t.eq(valid(layout, s, from, points, "customer"), nil)
			t.eq(points[#points].x, 41.5)
			t.eq(points[#points].z, 25.5)
			t.truthy(#points <= 5, `{#points} pontos`)
			layout.s5 = { i = "wall", x = 45, z = 20, r = 0 }
			local none, why = find(layout, from, at(41, 25))
			t.eq(none, nil)
			t.eq(why, "path")
		end)
		t.it("contorna obstáculo e parte de dentro de um objeto", function()
			local layout = room()
			for x = 41, 47 do
				layout[`c{x}`] = { i = "column_square", x = x, z = 24, r = 0 }
			end
			local s = state(layout)
			local points =
				AccessRoute.find(s, layout, DEPS, at(42, 27), at(42, 22), "customer") :: any
			t.eq(valid(layout, s, at(42, 27), points, "customer"), nil)
			local onTop = AccessRoute.find(s, layout, DEPS, at(44, 24), at(42, 22), "customer")
			t.truthy(onTop)
		end)
		t.it("porta de doca é só da equipe", function()
			local layout = room()
			for n = 4, 6 do
				layout[`s{n}`] = nil
			end
			layout.dock = { i = "dock_door", x = 44, z = 20, r = 0 }
			t.eq(select(2, find(layout, at(45, 10), at(45, 25), "customer")), "path")
			t.truthy((find(layout, at(45, 10), at(45, 25), "staff")))
		end)
		t.it("sobe e desce pela escada, com as pontas marcadas", function()
			local layout: { [string]: any } = {}
			for x = 40, 49 do
				for z = 20, 29 do
					if not (x >= 44 and x <= 45 and z >= 22 and z <= 25) then
						layout[`f{x}_{z}`] = { i = "floor_wood", x = x, z = z, f = 1, r = 0 }
					end
				end
			end
			t.eq(select(2, find(layout, at(45, 10), at(48, 28, 1))), "path")
			layout.up = { i = "stairs", x = 44, z = 22, f = 0, r = 0 }
			for r = 1, 2 do
				local a, b = at(45, 10), at(48, 28, 1)
				if r == 2 then
					a, b = b, a
				end
				local points = find(layout, a, b) :: any
				local ends = {}
				for _, p in points do
					if p.stairs then
						table.insert(ends, `{p.z}:{p.level}`)
					end
				end
				t.eq(table.concat(ends, " "), if r == 1 then "26:0 22:1" else "22:1 26:0")
				t.eq(points[#points].f, b.f)
			end
			t.eq(select(2, find(layout, at(45, 10), at(48, 28, 3))), "to")
		end)
		t.it("shopping: da rua a todo objeto que o Diagnóstico dá como acessível", function()
			local layout: { [string]: any } = {}
			for n, e in DemoMall.entries() do
				layout[`p{n}`] = e
			end
			local s = state(layout)
			local street = at(50, -1)
			local tried, slowest = 0, 0
			for pid, e in layout do
				local needs = AccessNeeds.ITEMS[e.i]
				local need = needs and needs[1]
				if not need or need.side == "inside" or Access.inoperative(s)[pid] then
					continue
				end
				local found = false
				for _, c in Access.sideCells(DEPS, e, need.side) do
					local x, z = c[1] + c[3], c[2] + c[4]
					if not found and Access.free(s.floors[e.f], 100, e.f, x, z) then
						local since = os.clock()
						local points =
							AccessRoute.find(s, layout, DEPS, street, at(x, z, e.f), need.who)
						slowest = math.max(slowest, os.clock() - since)
						if points then
							found = true
							t.eq(valid(layout, s, street, points, need.who), nil)
						end
					end
				end
				t.truthy(found, `{e.i} {pid} ({e.x},{e.z},{e.f})`)
				tried += 1
			end
			print(`    rotas: {tried} objetos, a mais lenta em {math.floor(slowest * 1e4) / 10} ms`)
			t.truthy(tried > 40)
		end)
	end)
end
