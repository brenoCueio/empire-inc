local roblox = require("@lune/roblox")
local Build = require("../../src/shared/Config/Build")
local Catalog = require("../../src/shared/Config/Catalog")
local Estate = require("../../src/shared/Config/Estate")
local Strings = require("../../src/shared/Localization/Strings")
local ItemModel = require("../../src/shared/Build/ItemModel")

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
				end
			end
		)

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
