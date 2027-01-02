-- Escreve as peças dos itens pedidos em JSON, para o render.py.
-- Uso: lune run tools/model-preview/dump -- saida.json id1 id2 ...
-- Com `@` antes, o resto é um pedido de açaí (RecipeLogic.code): desenha o copo.
-- Com `+` antes do id, desenha também a mercadoria do expositor cheio.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Catalog = require("../../src/shared/Config/Catalog")
local Estate = require("../../src/shared/Config/Estate")
local CupBuild = require("../../src/shared/Build/CupBuild")
local GoodsBuild = require("../../src/shared/Build/GoodsBuild")
local GoodsLayout = require("../../src/shared/Logic/GoodsLayout")
local ItemModel = require("../../src/shared/Build/ItemModel")
local Products = require("../../src/shared/Config/Products")
local Store = require("../../src/shared/Config/Store")
local Strings = require("../../src/shared/Localization/Strings")

local rbx = {
	Instance = roblox.Instance,
	Vector3 = roblox.Vector3,
	CFrame = roblox.CFrame,
	Color3 = roblox.Color3,
	Enum = roblox.Enum,
}
-- Produto de exemplo por tipo de expositor.
local SAMPLE = { shelf = "shelf", fridge = "freezer", bakery = "bakery" }

local function sample(itemId: string, kind: string): any
	local first
	for _, p in Products.LIST :: any do
		if p.display == SAMPLE[kind] then
			first = first or p
			if string.find(itemId, "produce") == nil or p.category == "produce" then
				return p
			end
		end
	end
	return first
end

local args = {}
for _, a in process.args do
	if a ~= "--" then
		table.insert(args, a)
	end
end

local function dumpParts(list: { any }): { any }
	local parts = {}
	for _, d in list do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local cf = d.CFrame
			table.insert(parts, {
				s = { d.Size.X, d.Size.Y, d.Size.Z },
				p = { cf.X, cf.Y, cf.Z },
				x = { cf.XVector.X, cf.XVector.Y, cf.XVector.Z },
				y = { cf.YVector.X, cf.YVector.Y, cf.YVector.Z },
				z = { cf.ZVector.X, cf.ZVector.Y, cf.ZVector.Z },
				c = { d.Color.R, d.Color.G, d.Color.B },
				t = d.Transparency,
				k = if d:IsA("Part") then d.Shape.Name else "Block",
				neon = d.Material.Name == "Neon",
				-- Ponto de marca com logotipo (o render pinta a imagem).
				brand = if (d:GetAttribute("BrandMark") or "logo") == "logo"
					then d:GetAttribute("Brand")
					else nil,
				back = d:GetAttribute("BrandFace") == "Front",
			})
		end
	end
	return parts
end

local out = {}
for i = 2, #args do
	local id = args[i]
	if string.sub(id, 1, 1) == "@" then
		local look = CupBuild.decode(string.sub(id, 2))
		assert(look, `pedido desconhecido: {id}`)
		local size = string.match(id, "^@([%w_]+)") :: string
		local cf = roblox.CFrame.Angles(0, math.pi, 0)
		table.insert(out, {
			id = id,
			name = (Strings.TABLES["pt-br"] :: any)[`product.{size}@bigacai`]
				or (Strings.TABLES["pt-br"] :: any)[`product.{size}`],
			price = (Products.get(size) :: any).refPrice,
			w = 1,
			d = 1,
			parts = dumpParts(CupBuild.parts(rbx, look, cf)),
		})
		continue
	end
	local goods = string.sub(id, 1, 1) == "+"
	id = if goods then string.sub(id, 2) else id
	local item = Catalog.get(id)
	assert(item, `item desconhecido: {id}`)
	local base = roblox.CFrame.new(0, 0, 0)
	local model = ItemModel.build(rbx, item, Estate.CELL, base, {
		floors = {},
		floorHeight = Estate.FLOOR_HEIGHT,
	})
	local display = Store.DISPLAYS[id]
	if goods and display and SAMPLE[display.kind] then
		local product = sample(id, display.kind)
		local levels = GoodsBuild.levels(rbx, model)
		for _, slot in GoodsLayout.slots(levels, display.units, display.sections or 1) do
			GoodsBuild.unit(rbx, product, slot, model.PrimaryPart.CFrame).Parent = model
		end
		print(`{id}: {#levels} níveis com {product.id}`)
	end
	table.insert(out, {
		id = id,
		name = (Strings.TABLES["pt-br"] :: any)[`item.{id}@bigacai`] or (
			Strings.TABLES["pt-br"] :: any
		)[`item.{id}`] or id,
		price = item.price,
		w = item.w * Estate.CELL,
		d = item.d * Estate.CELL,
		parts = dumpParts(model:GetDescendants()),
	})
end
fs.writeFile(args[1], serde.encode("json", out))
