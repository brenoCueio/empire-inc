local roblox = require("@lune/roblox")
local Build = require("../../src/shared/Config/Build")
local Assets = require("../../src/shared/Config/Assets")
local Catalog = require("../../src/shared/Config/Catalog")
local CornerShop = require("../../src/shared/Config/CornerShop")
local Estate = require("../../src/shared/Config/Estate")
local ItemModel = require("../../src/shared/Build/ItemModel")
local BuildLogic = require("../../src/shared/Logic/BuildLogic")
local EstateLogic = require("../../src/shared/Logic/EstateLogic")

local rbx = {
	Instance = roblox.Instance,
	Vector3 = roblox.Vector3,
	CFrame = roblox.CFrame,
	Color3 = roblox.Color3,
	Enum = roblox.Enum,
	UDim2 = roblox.UDim2,
}

-- Orçamento do celular para a cena piloto (fila 17): peças e luzes.
local PART_BUDGET = 900
local LIGHT_BUDGET = 16

return function(t)
	t.describe("Cena piloto: loja de esquina ao entardecer (fila 17)", function()
		t.it("toda peça cabe nas regras de construção, na ordem", function()
			local e = EstateLogic.new(Estate)
			for _, key in CornerShop.PARCELS do
				e.parcels[key] = true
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
			local bad = {}
			for n, entry in CornerShop.entries() do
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
		end)

		t.it("cabe no orçamento de peças e luzes do celular", function()
			local parts, lights, items = 0, 0, 0
			for _, e in CornerShop.entries() do
				local item = Catalog.get(e.i)
				-- Item com asset da Creator Store: conta as peças anotadas no
				-- registro (o Lune não tem o modelo; no jogo ele substitui o próprio).
				local entry = item and item.asset and Assets.byKey(item.asset)
				local noted = entry and entry.notes and string.match(entry.notes, "(%d+) peças")
				if item and noted then
					items += 1
					parts += tonumber(noted) :: number
				elseif item then
					local model = ItemModel.build(rbx, item, Estate.CELL, roblox.CFrame.new(), {})
					items += 1
					for _, d in model:GetDescendants() do
						if d:IsA("BasePart") then
							parts += 1
						elseif d:IsA("Light") then
							lights += 1
						end
					end
				end
			end
			print(`    esquina: {items} itens, {parts} peças, {lights} luzes`)
			t.truthy(parts <= PART_BUDGET, `{parts} peças > {PART_BUDGET}`)
			t.truthy(lights <= LIGHT_BUDGET, `{lights} luzes > {LIGHT_BUDGET}`)
		end)
	end)
end
