local Build = require("../../src/shared/Config/Build")
local Catalog = require("../../src/shared/Config/Catalog")
local DemoStore = require("../../src/shared/Config/DemoStore")
local Estate = require("../../src/shared/Config/Estate")
local BuildLogic = require("../../src/shared/Logic/BuildLogic")
local EstateLogic = require("../../src/shared/Logic/EstateLogic")

return function(t)
	t.describe("Supermercado de demonstração (DEV)", function()
		t.it("toda peça cabe nas regras de construção, na ordem", function()
			local e = EstateLogic.new(Estate)
			for _, key in DemoStore.PARCELS do
				e.parcels[key] = true
			end
			while e.floors < DemoStore.FLOORS do
				EstateLogic.buyFloor(e)
			end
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
			}
			local kinds = {}
			for n, entry in DemoStore.entries() do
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
				t.truthy(ok, `#{n} {entry.i} ({entry.x},{entry.z},{entry.f},{entry.r}): {err}`)
				if ok then
					BuildLogic.place(e, entry.i, entry.x, entry.z, entry.f, entry.r, 0)
					kinds[(Catalog.get(entry.i) :: any).category] = true
				end
			end
			-- Tem de tudo um pouco para validar a escala.
			for _, cat in
				{ "floors", "walls", "circulation", "store", "logistics", "furniture", "decor" }
			do
				t.truthy(kinds[cat], `sem item de {cat}`)
			end
			print(`       (demonstração com {BuildLogic.count(e.layout)} itens)`)
		end)
	end)
end
