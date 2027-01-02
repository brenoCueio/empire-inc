-- Escreve as peças dos itens pedidos em JSON, para o render.py.
-- Uso: lune run tools/model-preview/dump -- saida.json id1 id2 ...
-- Com `@` antes, o resto é um pedido de açaí (RecipeLogic.code): desenha o copo.
-- Com `#` antes, a sacola para viagem com os copos (pedidos separados por ";").
-- Com `~` antes, uma função com uniforme: ~funcao:peca:cor:bone (boneco simples).
-- Com `%` antes, uma unidade do produto na embalagem.
-- "+expositor=produto" escolhe a mercadoria desenhada.
-- Com `+` antes do id, desenha também a mercadoria do expositor cheio.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Catalog = require("../../src/shared/Config/Catalog")
local Estate = require("../../src/shared/Config/Estate")
local CupBuild = require("../../src/shared/Build/CupBuild")
local GoodsBuild = require("../../src/shared/Build/GoodsBuild")
local Packs = require("../../src/shared/Config/Packs")
local ItemModel = require("../../src/shared/Build/ItemModel")
local Products = require("../../src/shared/Config/Products")
local Store = require("../../src/shared/Config/Store")
local Strings = require("../../src/shared/Localization/Strings")
local UniformLogic = require("../../src/shared/Logic/UniformLogic")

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

local RACK = "fashion_tshirt_m"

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

-- Boneco R15 aproximado, de frente para +Z, com o uniforme por cima.
local BODY = {
	{ "Head", { 1.2, 1.2, 1.2 }, { 0, 4.7, 0 } },
	{ "UpperTorso", { 2, 1.6, 1 }, { 0, 3.3, 0 } },
	{ "LowerTorso", { 2, 0.4, 1 }, { 0, 2.3, 0 } },
	{ "LeftUpperArm", { 1, 1.2, 1 }, { -1.5, 3.4, 0 } },
	{ "RightUpperArm", { 1, 1.2, 1 }, { 1.5, 3.4, 0 } },
	{ "LeftLowerArm", { 1, 1.1, 1 }, { -1.5, 2.3, 0 } },
	{ "RightLowerArm", { 1, 1.1, 1 }, { 1.5, 2.3, 0 } },
	{ "LeftLeg", { 1, 2.1, 1 }, { -0.5, 1.05, 0 } },
	{ "RightLeg", { 1, 2.1, 1 }, { 0.5, 1.05, 0 } },
} :: { any }
local function worker(role: string, spec: any): { any }
	local base = roblox.CFrame.Angles(0, math.pi, 0)
	local shirt, legs = UniformLogic.body(spec)
	local list, at = {}, {}
	local function add(size: any, cf: any, c: any, shape: string?): any
		local p = roblox.Instance.new("Part")
		p.Size = roblox.Vector3.new(size[1], size[2], size[3])
		p.CFrame = cf
		p.Color = roblox.Color3.fromRGB(c[1], c[2], c[3])
		if shape then
			p.Shape = (roblox.Enum.PartType :: any)[shape]
		end
		table.insert(list, p)
		return p
	end
	for _, b in BODY do
		local cf = base * roblox.CFrame.new(b[3][1], b[3][2], b[3][3])
		at[b[1]] = cf
		local c = if string.find(b[1], "Leg") or b[1] == "LowerTorso"
			then legs
			elseif b[1] == "UpperTorso" or string.find(b[1], "UpperArm") then shirt
			else { 224, 172, 128 }
		add(b[2], cf, c)
	end
	for _, piece in UniformLogic.parts(spec, role) do
		local o = piece.offset
		local cf = at[piece.anchor]
			* roblox.CFrame.new(o[1], o[2], o[3])
			* roblox.CFrame.Angles(0, 0, math.rad(piece.angle or 0))
		local p = add(piece.size, cf, piece.color, piece.shape)
		if piece.brand then
			p:SetAttribute("Brand", piece.brand)
			p:SetAttribute("BrandFace", "Front")
		end
	end
	return list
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
	if string.sub(id, 1, 1) == "~" then
		local role, piece, color, cap = string.match(id, "^~([%w_]+):(%a+):(%d+):(%d)")
		assert(role and piece, `uniforme desconhecido: {id}`)
		local spec = { p = piece, c = tonumber(color) :: number, h = cap == "1" }
		local pt = Strings.TABLES["pt-br"] :: any
		table.insert(out, {
			id = id,
			name = `{pt[`staff.{role}`]}: {pt[`staff.uniform.{piece}`]}`,
			price = Store.STAFF[role].salary,
			w = 3,
			d = 2,
			parts = dumpParts(worker(role, spec)),
		})
		continue
	end
	if string.sub(id, 1, 1) == "#" then
		local cf = roblox.CFrame.new(0, 0.6, 0)
		table.insert(out, {
			id = id,
			name = "Sacola para viagem",
			price = 0,
			w = 1.5,
			d = 1,
			parts = dumpParts(CupBuild.bag(rbx, string.sub(id, 2), cf)),
		})
		continue
	end
	if string.sub(id, 1, 1) == "%" then
		local list = {}
		local pid = string.sub(id, 2)
		local product = Products.get(pid)
		assert(product, `produto desconhecido: {pid}`)
		local unit = GoodsBuild.unit(
			rbx,
			product,
			{
				x = 0,
				y = 0,
				z = 0,
				w = 1.4,
				h = 1.6,
				d = 1.4,
				section = 1,
			} :: any,
			roblox.CFrame.new()
		)
		table.insert(list, unit)
		for _, c in unit:GetChildren() do
			table.insert(list, c)
		end
		table.insert(out, {
			id = id,
			name = (Strings.TABLES["pt-br"] :: any)[`product.{pid}`] or pid,
			price = (product :: any).refPrice,
			w = 1,
			d = 1,
			parts = dumpParts(list),
		})
		continue
	end
	local goods = string.sub(id, 1, 1) == "+"
	id = if goods then string.sub(id, 2) else id
	local asked = string.match(id, "=(.+)$")
	id = string.match(id, "^[^=]+") :: string
	local item = Catalog.get(id)
	assert(item, `item desconhecido: {id}`)
	local base = roblox.CFrame.new(0, 0, 0)
	local model = ItemModel.build(rbx, item, Estate.CELL, base, {
		floors = {},
		floorHeight = Estate.FLOOR_HEIGHT,
	})
	local display = Store.DISPLAYS[id]
	if goods and display and (SAMPLE[display.kind] or display.kind == "rack") then
		local product = if asked
			then Products.get(asked)
			elseif display.kind == "rack" then Products.get(RACK)
			else sample(id, display.kind)
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and Packs.isSample(id, d.Name) then
				d.Transparency = 1
			end
		end
		local levels = GoodsBuild.levels(rbx, model)
		for _, slot in GoodsBuild.slots(levels, id, display, product) do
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
