--[[
	Desempenho: o terreno no limite (docs/ITEM_LIMIT.md). Monta a cidade e o
	terreno cheio com a API do Roblox no Lune e confere o que o limite protege:
	peças 3D, tamanho do salvamento e as contas que dependem do terreno.
]]
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Build = require("../../src/shared/Config/Build")
local Catalog = require("../../src/shared/Config/Catalog")
local City = require("../../src/shared/Config/City")
local DemoMall = require("../../src/shared/Config/DemoMall")
local Estate = require("../../src/shared/Config/Estate")
local Store = require("../../src/shared/Config/Store")
local BuildLogic = require("../../src/shared/Logic/BuildLogic")
local DemoFill = require("../../src/shared/Logic/DemoFill")
local LayoutView = require("../../src/shared/Logic/LayoutView")
local ShopLogic = require("../../src/shared/Logic/ShopLogic")
local CityBuilder = require("../../src/server/Core/CityBuilder")
local PartCount = require("../../src/shared/Build/PartCount")

local rbx = {
	Instance = roblox.Instance,
	Vector3 = roblox.Vector3,
	CFrame = roblox.CFrame,
	Color3 = roblox.Color3,
	Enum = roblox.Enum,
	UDim2 = roblox.UDim2,
	Vector2 = roblox.Vector2,
	Font = roblox.Font,
}

local CITY_BUDGET = 40_000 -- peças da cidade, sem os terrenos
local SAVE_LIMIT = 4_194_304 -- bytes de uma chave do DataStore

local function partsOf(id: string): number
	return PartCount.of(rbx, Catalog.get(id))
end

local function full(target: number): { any }
	return DemoFill.entries(
		DemoMall.entries(),
		BuildLogic,
		Catalog.get,
		Estate.gridCells(),
		Estate.MAX_FLOORS,
		target
	)
end

local function layoutFrom(entries: { any }): any
	local layout = {}
	for n, e in entries do
		layout[`p{n}`] = { i = e.i, x = e.x, z = e.z, f = e.f, r = e.r, t = 1767300000 }
	end
	return layout
end

local function ctx(): any
	return {
		getItem = Catalog.get,
		gridN = Estate.gridCells(),
		maxFloors = Estate.MAX_FLOORS,
		maxItems = Estate.MAX_ITEMS,
		maxParts = Estate.MAX_PARTS,
		partsOf = partsOf,
		ownsCell = function()
			return true
		end,
		floorAllowed = function(f)
			return f >= 0 and f < Estate.MAX_FLOORS
		end,
		sellRefund = 1,
		undoWindow = 0,
		paletteSize = #Build.PALETTE,
		materialCount = #Build.MATERIALS,
	}
end

return function(t)
	t.describe("Desempenho (terreno no limite)", function()
		local entries = full(Estate.MAX_ITEMS)
		local layout = layoutFrom(entries)

		t.it("o terreno cheio chega ao limite de itens dentro do orçamento de peças", function()
			t.eq(#entries, Estate.MAX_ITEMS)
			local parts = BuildLogic.partTotal(layout, partsOf)
			print(`       ({#entries} itens = {parts} peças 3D)`)
			t.truthy(parts <= Estate.MAX_PARTS, `{parts} peças`)
		end)

		t.it("o terreno cheio de teste segue as regras de espaço e de piso", function()
			local sample = full(1_800) -- o segundo shopping já começou
			local rules = ctx()
			local built = {}
			for n, e in sample do
				local ok, why =
					BuildLogic.validatePlace(built, rules, e.i, e.x, e.z, e.f, e.r, math.huge)
				t.truthy(ok, `{e.i} em {e.x},{e.z},{e.f}: {why}`)
				built[`p{n}`] = { i = e.i, x = e.x, z = e.z, f = e.f, r = e.r, t = 0 }
			end
		end)

		t.it("a cidade cabe no orçamento de peças", function()
			local game = roblox.Instance.new("DataModel")
			local workspace = game:GetService("Workspace")
			CityBuilder.build(rbx, City, Estate, workspace)
			local n = 0
			for _, d in workspace:GetDescendants() do
				if d:IsA("BasePart") then
					n += 1
				end
			end
			print(`       (cidade {n} peças)`)
			t.truthy(n <= CITY_BUDGET, `{n} peças na cidade`)
		end)

		t.it("o salvamento no pior caso usa menos da metade de uma chave", function()
			-- Toda peça com o nome mais comprido, pintada, com detalhe e posição
			-- de três algarismos.
			local longest = ""
			for _, item in Catalog.all() do
				if #item.id > #longest then
					longest = item.id
				end
			end
			local worst = {}
			for n = 1, Estate.MAX_ITEMS do
				worst[`p{1_000_000 + n}`] = {
					i = longest,
					x = 99,
					z = 99,
					f = 9,
					r = 3,
					t = 1767300000,
					c = #Build.PALETTE,
					m = #Build.MATERIALS,
					a = #Build.PALETTE,
					g = true,
				}
			end
			local bytes = #serde.encode("json", worst)
			print(
				`       (pior caso {bytes} bytes; o terreno de teste {#serde.encode("json", layout)})`
			)
			t.truthy(bytes < SAVE_LIMIT / 2, `{bytes} bytes`)
		end)

		t.it("a loja só percorre as peças que funcionam, com o mesmo resultado", function()
			local function works(id)
				return Catalog.get(id).layer == "object" or Store.DOORS[id] == true
			end
			local view = LayoutView.of(layout, works, 0)
			local function pids(list)
				local out = {}
				for _, d in ShopLogic.displays(list, Store) do
					table.insert(out, d.pid)
				end
				table.sort(out)
				return table.concat(out, ",")
			end
			t.eq(pids(view), pids(layout))
			t.eq(ShopLogic.checkouts(view, Store), ShopLogic.checkouts(layout, Store))
			t.eq(ShopLogic.hasDoor(view, Store), ShopLogic.hasDoor(layout, Store))
			t.truthy(BuildLogic.count(view) < Estate.MAX_ITEMS / 2)
		end)

		t.it("conferir só as peças em volta dá o mesmo que o mapa inteiro", function()
			local rules = ctx()
			rules.maxItems, rules.maxParts = math.huge, nil
			local occ = BuildLogic.occupancy(layout, rules)
			local ids = { "plant", "wall", "wall_door_triple", "floor_slab", "fridge_drinks" }
			local seed, blocked = 7, 0
			local function rnd(n)
				seed = (seed * 16807) % 2147483647
				return seed % n
			end
			for _ = 1, 400 do
				local item: any = Catalog.get(ids[rnd(#ids) + 1])
				local e = { i = item.id, x = rnd(95), z = rnd(95), f = rnd(10), r = rnd(4), t = 0 }
				local hit = false
				for _, c in BuildLogic.claims(item, e, Estate.MAX_FLOORS, 0) do
					hit = hit or occ[c[1]][BuildLogic.cellKey(c[2], c[3], c[4])] ~= nil
				end
				local _, why =
					BuildLogic.validatePlace(layout, rules, e.i, e.x, e.z, e.f, e.r, math.huge)
				if why ~= "out_of_bounds" then
					t.eq(why == "blocked", hit, `{e.i} {e.x},{e.z},{e.f},{e.r}`)
					blocked += if hit then 1 else 0
				end
			end
			t.truthy(blocked > 20 and blocked < 350, `{blocked} ocupados`)
		end)

		t.it("limite de peças 3D recusa com o motivo certo", function()
			local rules = ctx()
			rules.maxItems = math.huge
			rules.maxParts = BuildLogic.partTotal(layout, partsOf)
			local ok, why = BuildLogic.validatePlace({}, rules, "plant", 1, 1, 0, 0, math.huge)
			t.truthy(ok, why)
			ok, why = BuildLogic.validatePlace(layout, rules, "plant", 1, 1, 0, 0, math.huge)
			t.eq(ok, false)
			t.eq(why, "max_parts")
		end)
	end)

	t.describe("LayoutView", function()
		local function works(id)
			return id ~= "wall"
		end
		t.it("guarda a lista, refaz com touch e sozinha depois de um tempo", function()
			local layout: any = { a = { i = "plant", x = 1 }, b = { i = "wall" } }
			local first = LayoutView.of(layout, works, 10)
			t.eq(BuildLogic.count(first), 1)
			t.eq(first.a, layout.a) -- a mesma ficha, não uma cópia
			layout.c = { i = "plant" }
			t.eq(LayoutView.of(layout, works, 10.5), first)
			local before = LayoutView.revision(layout)
			LayoutView.touch(layout)
			t.eq(LayoutView.revision(layout), before + 1)
			t.eq(BuildLogic.count(LayoutView.of(layout, works, 10.5)), 2)
			layout.c = nil
			t.eq(BuildLogic.count(LayoutView.of(layout, works, 10.5 + LayoutView.MAX_AGE)), 1)
		end)
	end)
end
