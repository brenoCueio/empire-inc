local Build = require("../../src/shared/Config/Build")
local Catalog = require("../../src/shared/Config/Catalog")
local DemoMall = require("../../src/shared/Config/DemoMall")
local Estate = require("../../src/shared/Config/Estate")
local Store = require("../../src/shared/Config/Store")
local BuildLogic = require("../../src/shared/Logic/BuildLogic")
local Access = require("../../src/shared/Logic/Access")
local Parking = require("../../src/shared/Logic/Parking")
local EstateLogic = require("../../src/shared/Logic/EstateLogic")

local function estateWithMall()
	local e = EstateLogic.new(Estate)
	for _, key in DemoMall.PARCELS do
		e.parcels[key] = true
	end
	e.floors = DemoMall.FLOORS
	return e
end

return function(t)
	t.describe("Shopping demonstrativo, partes 1 a 3", function()
		t.it("toda entrada passa nas regras do jogador, na ordem (zero puladas)", function()
			local e = estateWithMall()
			local ctx = {
				getItem = Catalog.get,
				gridN = Estate.gridCells(),
				maxFloors = Estate.MAX_FLOORS,
				maxItems = Estate.MAX_ITEMS,
				ownsCell = function(x, z)
					return EstateLogic.ownsCell(e, x, z, Estate)
				end,
				floorAllowed = function(f)
					return EstateLogic.floorAllowed(e, f, Estate)
				end,
				sellRefund = Build.SELL_REFUND,
				undoWindow = Build.UNDO_WINDOW,
				paletteSize = #Build.PALETTE,
				materialCount = #Build.MATERIALS,
				placeRule = function(layout, id, x, z, f, r)
					local why = Parking.check(
						layout,
						Catalog,
						BuildLogic,
						Estate.gridCells(),
						id,
						x,
						z,
						f,
						r
					)
					return why and `parking_{why}`
				end,
			}
			local bad = {}
			for n, entry in DemoMall.entries() do
				local ok, err = BuildLogic.validatePlace(
					e.layout,
					ctx,
					entry.i,
					entry.x,
					entry.z,
					entry.f,
					entry.r,
					math.huge
				)
				if ok then
					BuildLogic.place(e, entry.i, entry.x, entry.z, entry.f, entry.r, 0)
				else
					table.insert(bad, `#{n} {entry.i} ({entry.x},{entry.z},{entry.r}): {err}`)
				end
			end
			t.eq(table.concat(bad, "; "), "")
			-- Montado: nas 40 vagas o carro entra e sai, e a pé se chega à rua.
			local survey = Parking.survey(e.layout, Catalog, BuildLogic, Estate.gridCells())
			local upper = 0
			for pid, s in survey do
				t.truthy(s.ok, `{pid} ({e.layout[pid].x},{e.layout[pid].z}): {s.reason}`)
				if e.layout[pid].f == 1 then
					upper += 1
					t.eq((s.route :: any)[#(s.route :: any)].y, Estate.FLOOR_HEIGHT)
				end
			end
			t.eq(upper, 9)
			local state = Access.new()
			Access.update(
				state,
				e.layout,
				{ catalog = Catalog, build = BuildLogic, size = Estate.gridCells() },
				function() end
			)
			t.eq(next(Access.inoperative(state)), nil)
			-- Parte 3: cliente e funcionário chegam a pé a todo andar (escadas do
			-- saguão), não só de elevador.
			for f = 1, DemoMall.FLOORS - 1 do
				t.truthy(state.arrives[f], `andar {f} sem acesso a pé`)
			end
		end)

		t.it("40 vagas, 4 caixas, uma só porta para a rua e folga de itens", function()
			local spots, checkouts, outside, items = 0, 0, 0, 0
			for _, entry in DemoMall.entries() do
				items += 1
				if entry.i == "parking_spot" then
					spots += 1
				elseif Store.CHECKOUTS[entry.i] then
					checkouts += 1
				elseif Store.DOORS[entry.i] and entry.z == 20 and (entry.f or 0) == 0 then
					outside += 1
				end
			end
			print(`    shopping partes 1 a 3: {items} itens`)
			t.eq(spots, 40)
			t.eq(checkouts, 6) -- 4 no supermercado + 2 no restaurante
			t.eq(outside, 1)
			-- Teto da planta: o terreno aceita muito mais (Estate.MAX_ITEMS), mas
			-- ela precisa abrir rápido no Modo de teste.
			t.truthy(items <= 3000, `{items} itens nas partes 1 a 3`)
		end)

		t.it('cada atalho "Ir ao ponto" acha a peça no andar certo e tem texto pt e en', function()
			local Strings = require("../../src/shared/Localization/Strings")
			for _, spot in DemoMall.SPOTS do
				local found = false
				for _, entry in DemoMall.entries() do
					if entry.i == spot.id and entry.f == spot.f then
						found = true
						break
					end
				end
				t.truthy(found, `{spot.key}: {spot.id} no andar {spot.f}`)
				local key = `dev.spot.{spot.key}`
				t.truthy(
					Strings.TABLES["pt-br"][key] and Strings.TABLES.en[key],
					`sem texto: {key}`
				)
			end
		end)

		t.it("terraço ocupado e com guarda-corpo em toda a borda (quadro MM)", function()
			local objects, rails = 0, 0
			for _, entry in DemoMall.entries() do
				if entry.f == 4 then
					local item = Catalog.get(entry.i)
					if entry.i == "railing_glass" then
						rails += 1
					elseif item and item.layer == "object" then
						objects += 1
					end
				end
			end
			t.truthy(objects >= 30, `peças no terraço: {objects}`)
			t.eq(rails, 2 * (36 + 20))
		end)

		t.it(
			"parte 3: praça de alimentação, restaurante, cinema, academia e escritório",
			function()
				local count: { [string]: number } = {}
				for _, entry in DemoMall.entries() do
					if entry.f >= 1 then
						count[entry.i] = (count[entry.i] or 0) + 1
					end
				end
				t.eq(count.table, 18) -- 6 na praça de alimentação + 12 no restaurante
				t.eq(count.cinema_seats, 12) -- 6 fileiras de 6 lugares
				t.eq(count.cinema_screen, 1)
				t.truthy(
					(count.treadmill or 0) + (count.exercise_bike or 0) + (count.weight_bench or 0)
						>= 10
				)
				t.truthy((count.l_desk_top or 0) >= 4)
				t.eq(count.griddle, 1)
				t.truthy((count.chair or 0) >= 72, `cadeiras nas mesas: {count.chair or 0}`)
			end
		)
	end)
end
