-- Peças da Vitrine das marcas (Config/DemoBrands) e as câmeras de cada ponto,
-- para conferir o enquadramento sem abrir o Roblox (showcase.py).
-- Uso: lune run tools/model-preview/showcase -- saida.json
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Assets = require("../../src/shared/Config/Assets")
local BuildLogic = require("../../src/shared/Logic/BuildLogic")
local Catalog = require("../../src/shared/Config/Catalog")
local DemoBrands = require("../../src/shared/Config/DemoBrands")
local Estate = require("../../src/shared/Config/Estate")
local GoodsBuild = require("../../src/shared/Build/GoodsBuild")
local ItemModel = require("../../src/shared/Build/ItemModel")
local Packs = require("../../src/shared/Config/Packs")
local Products = require("../../src/shared/Config/Products")
local Store = require("../../src/shared/Config/Store")

local rbx = {
	Instance = roblox.Instance,
	Vector3 = roblox.Vector3,
	CFrame = roblox.CFrame,
	Color3 = roblox.Color3,
	Enum = roblox.Enum,
	UDim2 = roblox.UDim2,
}
local function load(key: string): any
	local entry = Assets.byKey(key)
	local path = entry and `assets/{entry.category}/{entry.name}.rbxm`
	return if path and fs.isFile(path) then roblox.deserializeModel(fs.readFile(path))[1] else nil
end

local parts, at = {}, {}
for _, e in DemoBrands.entries() do
	local item = Catalog.get(e.i) :: any
	local x, z = BuildLogic.localCenter(item, e.x, e.z, e.r, Estate.CELL)
	local cf = roblox.CFrame.new(x, 0, z) * roblox.CFrame.Angles(0, -e.r * math.pi / 2, 0)
	local model = ItemModel.build(rbx, item, Estate.CELL, cf, {
		floors = 1,
		floorHeight = Estate.FLOOR_HEIGHT,
		assets = load,
	})
	local goods = DemoBrands.GOODS[`{e.x},{e.z}`]
	local d = Store.DISPLAYS[e.i]
	if item.layer ~= "floor" then
		at[`{e.x},{e.z}`] = cf * roblox.CFrame.Angles(0, e.r * math.pi / 2, 0)
	end
	if goods and d then
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") and Packs.isSample(e.i, p.Name) then
				p.Transparency = 1
			end
		end
		local product = Products.get(goods[1])
		for _, slot in GoodsBuild.slots(GoodsBuild.levels(rbx, model), e.i, d, product) do
			GoodsBuild.unit(rbx, product, slot, model.PrimaryPart.CFrame).Parent = model
		end
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 0.6 then
			local c = p.CFrame
			table.insert(parts, {
				s = { p.Size.X, p.Size.Y, p.Size.Z },
				p = { c.X, c.Y, c.Z },
				x = { c.XVector.X, c.XVector.Y, c.XVector.Z },
				y = { c.YVector.X, c.YVector.Y, c.YVector.Z },
				z = { c.ZVector.X, c.ZVector.Y, c.ZVector.Z },
				-- Lugar da marca em rosa forte, para conferir se aparece.
				c = if p:GetAttribute("Brand")
					then { 1, 0.1, 0.6 }
					else { p.Color.R, p.Color.G, p.Color.B },
				k = if p:IsA("Part") then p.Shape.Name else "Block",
			})
		end
	end
end

local cams = {}
for _, spot in DemoBrands.SPOTS do
	local cf, x = at[`{spot.x},{spot.z}`], spot.shift or 0
	local from = (cf * roblox.CFrame.new(x, spot.up, spot.dist)).Position
	local to = (cf * roblox.CFrame.new(x, spot.at, 0)).Position
	table.insert(cams, {
		key = spot.key,
		from = { from.X, from.Y, from.Z },
		to = { to.X, to.Y, to.Z },
	})
end
fs.writeFile(process.args[#process.args], serde.encode("json", { parts = parts, cams = cams }))
