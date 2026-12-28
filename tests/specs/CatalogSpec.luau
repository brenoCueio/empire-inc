local roblox = require("@lune/roblox")
local Build = require("../../src/shared/Config/Build")
local Catalog = require("../../src/shared/Config/Catalog")
local Estate = require("../../src/shared/Config/Estate")
local Strings = require("../../src/shared/Localization/Strings")
local ItemModel = require("../../src/shared/Build/ItemModel")
local DemoStore = require("../../src/shared/Config/DemoStore")

local rbx = {
	Instance = roblox.Instance,
	Vector3 = roblox.Vector3,
	CFrame = roblox.CFrame,
	Color3 = roblox.Color3,
	Enum = roblox.Enum,
}

local function countParts(model): number
	local n = 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

return function(t)
	t.describe("Catalog e ItemModel", function()
		t.it("ids únicos, categorias válidas, nomes nos dois idiomas", function()
			local seen = {}
			local categories = {}
			for _, c in Catalog.CATEGORIES do
				categories[c] = true
				t.truthy(
					Strings.TABLES["pt-br"][`build.cat.{c}`] and Strings.TABLES.en[`build.cat.{c}`],
					c
				)
			end
			for _, item in Catalog.all() do
				t.falsy(seen[item.id], `id repetido {item.id}`)
				seen[item.id] = true
				t.truthy(categories[item.category], `{item.id} categoria`)
				t.truthy(
					item.layer == "floor" or item.layer == "object" or item.layer == "edge",
					`{item.id} layer`
				)
				t.truthy(
					item.price > 0 and math.floor(item.price) == item.price,
					`{item.id} preço`
				)
				t.truthy(
					item.w >= 1 and item.d >= 1 and item.w <= Estate.PARCEL_CELLS,
					`{item.id} tamanho`
				)
				local key = `item.{item.id}`
				t.truthy(Strings.TABLES["pt-br"][key] and Strings.TABLES.en[key], `sem nome: {key}`)
				local desc = `desc.{item.id}`
				t.truthy(
					Strings.TABLES["pt-br"][desc] and Strings.TABLES.en[desc],
					`sem descrição: {desc}`
				)
				t.eq(Catalog.get(item.id), item)
			end
		end)

		t.it(
			"materiais do catálogo e da paleta existem no Roblox e têm nome traduzido",
			function()
				for _, item in Catalog.all() do
					t.truthy(
						pcall(function()
							return (roblox.Enum.Material :: any)[item.material]
						end),
						`{item.id}: {item.material}`
					)
				end
				for _, m in Build.MATERIALS do
					t.truthy(
						Strings.TABLES["pt-br"][`material.{m}`]
							and Strings.TABLES.en[`material.{m}`],
						m
					)
					t.truthy(
						pcall(function()
							return (roblox.Enum.Material :: any)[m]
						end),
						`material {m} existe no Roblox`
					)
				end
			end
		)

		t.it("cor de detalhe muda só pés/moldura, não o corpo (A11)", function()
			local item = Catalog.get("table") :: any
			local base = roblox.CFrame.new(0, 0, 0)
			local plain = ItemModel.build(rbx, item, Estate.CELL, base, { color = { 10, 20, 30 } })
			local accented = ItemModel.build(
				rbx,
				item,
				Estate.CELL,
				base,
				{ color = { 10, 20, 30 }, accent = { 200, 0, 0 } }
			)
			local changed, same = 0, 0
			for _, p in accented:GetDescendants() do
				if p:IsA("BasePart") and p.Name ~= "Root" then
					local q = plain:FindFirstChild(p.Name, true)
					if q and q.Color == p.Color then
						same += 1
					elseif q then
						changed += 1
						t.eq(p.Color, roblox.Color3.fromRGB(200, 0, 0))
					end
				end
			end
			t.truthy(changed > 0, "nenhuma peça de detalhe mudou")
			t.truthy(same > 0, "o corpo também mudou")
		end)

		t.it("V50: pelo menos 50 módulos estruturais (pisos, paredes, circulação)", function()
			local n = #Catalog.byCategory("floors")
				+ #Catalog.byCategory("walls")
				+ #Catalog.byCategory("circulation")
			print(`    módulos estruturais: {n}`)
			t.truthy(n >= 50, `só {n} módulos`)
		end)

		t.it("acabamentos prontos apontam para cor e material válidos, com nome", function()
			local seen = {}
			for _, f in Build.FINISHES do
				t.falsy(seen[f.id], `acabamento repetido {f.id}`)
				seen[f.id] = true
				t.truthy(Build.PALETTE[f.c] ~= nil, `{f.id}: cor {f.c}`)
				t.truthy(Build.MATERIALS[f.m] ~= nil, `{f.id}: material {f.m}`)
				t.truthy(
					Strings.TABLES["pt-br"][`finish.{f.id}`] and Strings.TABLES.en[`finish.{f.id}`],
					f.id
				)
			end
			-- Índices antigos ficam onde estavam (salvos no layout).
			t.eq(Build.MATERIALS[12], "Glass")
			t.eq(#Build.PALETTE >= 32, true)
		end)

		t.it("orçamento de peças: supermercado demo cabe no limite do celular", function()
			-- Régua da fila 17: o demo (191 itens, 2 andares) é a loja pequena de
			-- referência. Medido no celular pela thread do PC; aqui só garantimos
			-- que o número de peças não cresce sem ninguém perceber.
			local total, items = 0, 0
			local worst, worstId = 0, ""
			for _, e in DemoStore.entries() do
				local item = Catalog.get(e.i)
				if item then
					local model =
						ItemModel.build(rbx, item, Estate.CELL, roblox.CFrame.new(0, 0, 0), {
							floors = DemoStore.FLOORS,
							floorHeight = Estate.FLOOR_HEIGHT,
						})
					local n = countParts(model)
					total += n
					items += 1
					if n > worst then
						worst, worstId = n, e.i
					end
				end
			end
			print(`    demo: {items} itens, {total} peças (maior: {worstId} com {worst})`)
			t.truthy(total <= 1200, `demo com {total} peças (régua: 587 em 12/2026)`)
		end)

		t.it("todo item vira modelo com Root invisível, peças ancoradas e leves", function()
			for _, item in Catalog.all() do
				local ok, model =
					pcall(ItemModel.build, rbx, item, Estate.CELL, roblox.CFrame.new(0, 0, 0), {
						floors = Estate.MAX_FLOORS,
						floorHeight = Estate.FLOOR_HEIGHT,
					})
				t.truthy(ok, `{item.id}: {model}`)
				if ok then
					t.truthy(model.PrimaryPart, `{item.id} sem PrimaryPart`)
					for _, d in model:GetDescendants() do
						if d:IsA("BasePart") then
							t.truthy(d.Anchored, `{item.id}.{d.Name}`)
						end
					end
					local parts = countParts(model)
					t.truthy(parts <= 40, `{item.id} com {parts} peças`)
				end
			end
		end)
	end)
end
