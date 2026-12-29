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
	t.describe("Shopping demonstrativo, partes 1 e 2", function()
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
			t.truthy(state.arrives[1])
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
			print(`    shopping partes 1 e 2: {items} itens`)
			t.eq(spots, 40)
			t.eq(checkouts, 4)
			t.eq(outside, 1)
			-- Planta inteira fecha em 1.350 itens; partes 1 e 2 deixam espaço
			-- para a parte 3 (1.040 combinado com a integração em 2026-12-29,
			-- por causa da sinalização e da luz da garagem).
			t.truthy(items <= 1040, `{items} itens nas partes 1 e 2`)
		end)
	end)
end
