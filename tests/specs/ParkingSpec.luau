--!strict
local Parking = require("../../src/shared/Logic/Parking")
local Infra = require("../../src/shared/Config/Infra")
local Build = require("../../src/shared/Logic/BuildLogic")
local Catalog = require("../../src/shared/Config/Catalog")
local DemoMall = require("../../src/shared/Config/DemoMall")
local DemoStore = require("../../src/shared/Config/DemoStore")
local Dimensions = require("../../src/shared/Config/Dimensions")
local Estate = require("../../src/shared/Config/Estate")
local Strings = require("../../src/shared/Localization/Strings")

local N = 100

return function(t)
	local function find(layout, busy)
		return Parking.find(layout, Catalog, Build, N, busy or {})
	end
	local function survey(layout)
		return Parking.survey(layout, Catalog, Build, N)
	end
	local function check(layout, x, z, r, f)
		return (Parking.check(layout, Catalog, Build, N, "parking_spot", x, z, f or 0, r))
	end
	-- Rua 6 × 3 da rampa para dentro e rua lateral para a direita em z 3..5.
	local function street(length: number?)
		local layout = {}
		layout.gate = { i = "road_3", x = 49, z = 0, r = 0 }
		for n = 0, (length or 6) - 1 do
			layout[`s{n}`] = { i = "road_3", x = 49 + 3 * n, z = 3, r = 0 }
		end
		return layout
	end
	-- Chão de uma fileira de vagas atrás (z 6..10) ou na frente dessa rua.
	local function pave(layout, name, x, z, w, d)
		for dx = 0, w - 1 do
			for dz = 0, d - 1 do
				layout[`{name}{dx}_{dz}`] = { i = "road_1", x = x + dx, z = z + dz, r = 0 }
			end
		end
	end

	t.describe("Acesso das vagas", function()
		t.it("vários carros no mesmo instante: ruas calculadas uma vez, mesma resposta", function()
			local layout = {
				a = { i = "parking_spot", x = 49, z = 0, r = 0, o = true },
				b = { i = "parking_spot", x = 53, z = 0, r = 0, o = true },
			}
			local shared: any, busy = {}, {}
			for _ = 1, 3 do
				local one = find(layout, busy)
				local map = shared.map
				local two = Parking.find(layout, Catalog, Build, N, busy, nil, shared)
				t.truthy(map == nil or shared.map == map, "refez as ruas")
				t.eq(two and two.pid, one and one.pid)
				if one then
					busy[one.pid] = true
				end
			end
			t.truthy(shared.net and shared.map)
		end)

		t.it("vaga direta, ocupada ou invertida", function()
			local layout = { a = { i = "parking_spot", x = 49, z = 0, r = 0, o = true } }
			t.truthy(find(layout))
			t.falsy(find(layout, { a = true }))
			layout.a.r = 2
			t.falsy(find(layout))
		end)
		t.it("rua contínua, bloqueio e vaga lateral", function()
			local layout = {
				a = { i = "parking_spot", x = 52, z = 3, r = 3, o = true },
				b = { i = "road_3", x = 49, z = 0, r = 0 },
				c = { i = "road_3", x = 49, z = 3, r = 0 },
			}
			t.truthy(find(layout))
			layout.d = { i = "shelf", x = 49, z = 2, r = 0 }
			t.falsy(find(layout))
			layout.d = nil
			layout.b = nil
			t.falsy(find(layout))
			t.eq(survey(layout).a.reason, "disconnected")
		end)
		t.it("cinco vagas lado a lado dividem a mesma faixa", function()
			local layout = street()
			pave(layout, "p", 49, 6, 15, 5)
			for n = 0, 4 do
				t.eq(check(layout, 49 + 3 * n, 6, 0), nil, `vaga {n}`)
				layout[`v{n}`] = { i = "parking_spot", x = 49 + 3 * n, z = 6, r = 0 }
			end
			local states = survey(layout)
			for n = 0, 4 do
				t.truthy(states[`v{n}`].ok, `v{n}: {states[`v{n}`].reason}`)
			end
		end)
		t.it("duas fileiras usam a rua do meio", function()
			-- Rua em z 8..10; fileiras em z 3..7 (entra por +Z) e 11..15.
			local layout = {}
			pave(layout, "g", 47, 0, 3, 11)
			pave(layout, "r", 50, 3, 9, 13)
			for n = 0, 2 do
				layout[`a{n}`] = { i = "parking_spot", x = 50 + 3 * n, z = 3, r = 2 }
				layout[`b{n}`] = { i = "parking_spot", x = 50 + 3 * n, z = 11, r = 0 }
			end
			for pid, s in survey(layout) do
				t.truthy(s.ok, `{pid}: {s.reason}`)
			end
		end)
		t.it("recusa grama, piso de loja, falta de manobra e obstáculo", function()
			local layout = street()
			t.eq(check(layout, 49, 6, 0), "ground") -- grama
			layout.m = { i = "floor_marble_big", x = 49, z = 6, r = 0 }
			t.eq(check(layout, 49, 6, 0), "ground") -- mármore
			layout.m = nil
			pave(layout, "p", 49, 6, 3, 5)
			t.eq(check(layout, 49, 6, 0), nil)
			t.eq(check(layout, 49, 6, 2), "maneuver") -- entrada para a grama
			layout.s1 = nil
			pave(layout, "q", 52, 6, 3, 5)
			pave(layout, "l", 52, 4, 3, 2) -- só dois blocos de fundo
			t.eq(check(layout, 52, 6, 0), "maneuver")
			layout.box = { i = "pallet", x = 50, z = 4, r = 0 }
			t.eq(check(layout, 49, 6, 0), "obstacle")
		end)
		t.it("parede fecha a rua e a vaga volta sozinha quando ela sai", function()
			local layout = street(3)
			pave(layout, "p", 55, 6, 3, 5)
			layout.v = { i = "parking_spot", x = 55, z = 6, r = 0 }
			t.truthy(survey(layout).v.ok)
			-- Parede atravessada na rua, longe da vaga.
			layout.w = { i = "wall", x = 52, z = 4, r = 3 }
			t.eq(survey(layout).v.reason, "disconnected")
			layout.w = nil
			t.truthy(survey(layout).v.ok)
			-- Parede na boca da vaga.
			layout.w = { i = "wall", x = 56, z = 6, r = 0 }
			t.eq(survey(layout).v.reason, "obstacle")
			layout.w = nil
			-- Apagar um bloco da manobra ou do chão da vaga.
			layout.p1_2 = nil
			t.eq(survey(layout).v.reason, "ground")
			layout.p1_2 = { i = "road_1", x = 56, z = 8, r = 0 }
			layout.s2 = nil
			t.eq(survey(layout).v.reason, "maneuver")
		end)
		t.it("carro não atravessa loja: piso de pedestre não é rua", function()
			local layout = street(3)
			pave(layout, "p", 55, 6, 3, 5)
			layout.v = { i = "parking_spot", x = 55, z = 6, r = 0 }
			layout.s1 = nil
			pave(layout, "x", 52, 3, 3, 3)
			t.truthy(survey(layout).v.ok)
			layout.x1_1.i = "floor_tile"
			t.eq(survey(layout).v.reason, "disconnected")
		end)
		t.it("o caminho vai da rua à vaga, um bloco por vez", function()
			local layout = street()
			pave(layout, "p", 61, 6, 3, 5)
			layout.v = { i = "parking_spot", x = 61, z = 6, r = 0 }
			local route = (find(layout) :: any).route
			t.truthy(route[1].z < 0)
			t.eq(route[#route].x, 62)
			t.eq(route[#route].z, 8)
			for i = 2, #route - 1 do
				local a, b = route[i - 1], route[i]
				t.eq(math.abs(a.x - b.x) + math.abs(a.z - b.z), 1)
				t.eq(b.f, 0)
			end
		end)
	end)

	t.describe("Regra de colocação da vaga (BuildLogic)", function()
		local function ctx()
			return {
				getItem = Catalog.get,
				gridN = N,
				maxFloors = Estate.MAX_FLOORS,
				maxItems = Estate.MAX_ITEMS,
				ownsCell = function()
					return true
				end,
				floorAllowed = function(f)
					return f < 3
				end,
				sellRefund = 0.5,
				undoWindow = 60,
				paletteSize = 1,
				materialCount = 1,
				placeRule = function(layout, id, x, z, f, r)
					local why = Parking.check(layout, Catalog, Build, N, id, x, z, f, r)
					return why and `parking_{why}`
				end,
			} :: any
		end
		t.it("sem conexão pode colocar; sem asfalto ou sobreposta, não", function()
			local layout = {}
			pave(layout, "p", 10, 10, 3, 8)
			local ok, err =
				Build.validatePlace(layout, ctx(), "parking_spot", 10, 13, 0, 0, math.huge)
			t.truthy(ok, err)
			layout.v = { i = "parking_spot", x = 10, z = 13, f = 0, r = 0, t = 0 }
			t.eq(survey(layout).v.reason, "disconnected")
			ok, err = Build.validatePlace(layout, ctx(), "parking_spot", 10, 12, 0, 2, math.huge)
			t.eq(err, "blocked")
			ok, err = Build.validatePlace(layout, ctx(), "parking_spot", 30, 30, 0, 0, math.huge)
			t.eq(err, "parking_ground")
			ok, err = Build.validateMove(layout, ctx(), "v", 10, 13, 0, 2)
			t.eq(err, "parking_maneuver")
		end)
		t.it("segundo andar: mesma regra, no mesmo nível", function()
			local layout = {}
			pave(layout, "p", 10, 10, 3, 8)
			t.eq(check(layout, 10, 13, 0, 1), "ground")
			for _, e in layout do
				e.f = 1
			end
			t.eq(check(layout, 10, 13, 0, 1), nil)
			layout.v = { i = "parking_spot", x = 10, z = 13, f = 1, r = 0 }
			t.eq(survey(layout).v.reason, "disconnected") -- falta a rampa
		end)
	end)

	t.describe("Pavimentos e manobra (Config/Infra)", function()
		t.it("todo pavimento do catálogo tem propriedades, e vice-versa", function()
			local seen = 0
			for _, item in Catalog.all() do
				if item.shape == "paving" then
					seen += 1
					t.truthy(Infra.SURFACES[item.id], item.id)
					t.eq(item.category, "infra")
				end
			end
			for id in Infra.SURFACES do
				t.truthy(Catalog.get(id), id)
				seen -= 1
			end
			t.eq(seen, 0)
			t.falsy(Infra.surface("floor_marble_big").vehicles)
			t.falsy(Infra.surface("floor_wood").parking)
			t.falsy(Infra.surface("garage_floor_3").trucks)
		end)
		t.it("três blocos bastam para o carro; van pede vaga maior", function()
			local w, d = Dimensions.PARKING_W_CELLS * 4, Dimensions.PARKING_D_CELLS * 4
			local aisle = Infra.MANEUVER_CELLS * 4
			t.truthy(Parking.fits(Infra.VEHICLES.car, w, d, aisle))
			t.falsy(Parking.fits(Infra.VEHICLES.car, w, d, 4), "um bloco")
			t.falsy(Parking.fits(Infra.VEHICLES.van, w, d, aisle))
			t.truthy(Parking.fits(Infra.VEHICLES.van, 5 * 4, 7 * 4, aisle))
		end)
		t.it("cada recusa tem texto nas duas línguas", function()
			for _, why in { "ground", "maneuver", "obstacle" } do
				for _, locale in { "pt-br", "en" } do
					t.truthy(Strings.TABLES[locale][`notify.build.parking_{why}`], why)
				end
			end
		end)
	end)

	t.describe("Sinalização de garagem", function()
		-- Pista de 3 células da rua (z 0) até uma vaga no fundo.
		local function lot(extra: { any })
			local layout: { [string]: any } = {
				spot = { i = "parking_spot", x = 49, z = 9, r = 0 },
			}
			for n, z in { 0, 3, 6 } do
				layout[`road{n}`] = { i = "asphalt_dark_3", x = 49, z = z, r = 0 }
			end
			layout.ground = { i = "asphalt_dark_6", x = 49, z = 9, r = 0 }
			for n, e in extra do
				layout[`extra{n}`] = e
			end
			-- Muro dos dois lados: a única entrada é a pista.
			for z = 0, 14 do
				layout[`left{z}`] = { i = "wall_brick", x = 49, z = z, r = 3 }
				layout[`right{z}`] = { i = "wall_brick", x = 51, z = z, r = 1 }
			end
			return layout
		end
		t.it("carro passa por faixa, seta, lombada e cancela", function()
			t.truthy(survey(lot({})).spot.ok, "sem nada")
			for _, id in { "crosswalk", "road_arrow", "road_arrow_turn", "speed_bump" } do
				t.truthy(survey(lot({ { i = id, x = 49, z = 4, r = 0 } })).spot.ok, id)
			end
			t.truthy(
				survey(lot({ { i = "parking_gate", x = 49, z = 4, r = 0 } })).spot.ok,
				"cancela"
			)
		end)
		t.it("mureta e espelho no meio da pista continuam fechando", function()
			for _, e in
				{
					{ i = "parking_parapet", x = 49, z = 4, r = 0 },
					{ i = "convex_mirror", x = 50, z = 4, r = 0 },
				}
			do
				t.falsy(survey(lot({ e })).spot.ok, e.i)
			end
		end)
	end)

	t.describe("Vagas das plantas de demonstração", function()
		for name, demo in { shopping = DemoMall, supermercado = DemoStore } :: { [string]: any } do
			t.it(`{name}: toda vaga funciona`, function()
				local layout = {}
				for n, e in demo.entries() do
					layout[`p{n}`] = e
				end
				local bad, total, t0 = {}, 0, os.clock()
				local states = survey(layout)
				local ms = (os.clock() - t0) * 1000
				for pid, s in states do
					total += 1
					if not s.ok then
						local e = layout[pid]
						table.insert(bad, `({e.x},{e.z},{e.r}): {s.reason}`)
					end
				end
				print(`    {name}: {total} vagas em {math.floor(ms * 10) / 10} ms`)
				t.truthy(total > 0)
				t.eq(table.concat(bad, "; "), "")
			end)
		end
	end)
end
