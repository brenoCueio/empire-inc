--[[
	Embalagens de roupa, calçado, ferramenta e autopeça (Config/Packs).
]]
local roblox = require("@lune/roblox")
local Brands = require("../../src/shared/Config/Brands")
local GoodsBuild = require("../../src/shared/Build/GoodsBuild")
local GoodsLayout = require("../../src/shared/Logic/GoodsLayout")
local ItemModel = require("../../src/shared/Build/ItemModel")
local Catalog = require("../../src/shared/Config/Catalog")
local Packs = require("../../src/shared/Config/Packs")
local Products = require("../../src/shared/Config/Products")
local Store = require("../../src/shared/Config/Store")

local rbx = {
	Instance = roblox.Instance,
	Vector3 = roblox.Vector3,
	CFrame = roblox.CFrame,
	Color3 = roblox.Color3,
	Enum = roblox.Enum,
}

return function(t)
	t.describe("Packs (roupas, calçados, ferramentas e autopeças)", function()
		t.it("toda família da lista existe e tem marca com embalagem", function()
			local seen: { [string]: boolean } = {}
			for _, p in Products.LIST :: any do
				local key = p.family or p.id
				if Packs.FORM[key] then
					seen[key] = true
					t.eq(GoodsLayout.formOf(p), Packs.FORM[key], p.id)
					t.truthy(Brands.label(p), `{p.id} sem rótulo`)
				end
				if p.segment == "fashion" or p.segment == "workshop" then
					t.truthy(Packs.FORM[key], `{p.id} sem embalagem`)
				end
			end
			for key in Packs.FORM do
				t.truthy(seen[key], `{key}: produto não existe`)
			end
		end)

		t.it("unidade: peças dentro do espaço, com lugar para a marca", function()
			for _, p in Products.LIST :: any do
				if Packs.recipe(p) then
					local slot = { x = 0, y = 0, z = 0, w = 1, h = 1, d = 1, section = 1 }
					local unit = GoodsBuild.unit(rbx, p, slot :: any, roblox.CFrame.new())
					local front = unit:FindFirstChild("Front")
					t.truthy(front, `{p.id} sem Front`)
					local all = unit:GetChildren()
					t.truthy(#all <= 5, `{p.id}: {#all + 1} peças`)
					table.insert(all, unit)
					for _, part in all do
						local cf, s = part.CFrame, part.Size
						local function half(axis: string): number
							return (
								math.abs((cf.XVector :: any)[axis]) * s.X
								+ math.abs((cf.YVector :: any)[axis]) * s.Y
								+ math.abs((cf.ZVector :: any)[axis]) * s.Z
							) / 2
						end
						local at = `{p.id}.{part.Name}`
						t.truthy(math.abs(cf.X) + half("X") <= 0.5, `{at}: largura`)
						t.truthy(math.abs(cf.Z) + half("Z") <= 0.5, `{at}: fundura`)
						t.truthy(
							cf.Y - half("Y") >= -0.02 and cf.Y + half("Y") <= 1,
							`{at}: altura`
						)
						-- Nada na frente do nome da marca.
						if part ~= front and part ~= unit then
							local over = math.abs(cf.X - front.CFrame.X)
									< half("X") + front.Size.X / 2
								and math.abs(cf.Y - front.CFrame.Y)
									< half("Y") + front.Size.Y / 2
							t.falsy(
								over and cf.Z + half("Z") > front.CFrame.Z + front.Size.Z / 2,
								`{at}: cobre a marca`
							)
						end
					end
				end
			end
		end)

		t.it("expositor de moda: uma posição por unidade, sem sobrepor", function()
			for id, spec in Store.DISPLAYS :: any do
				if spec.kind ~= "rack" then
					continue
				end
				t.truthy(Packs.RACKS[id], `{id} sem barra nem prateleira`)
				local item = Catalog.get(id)
				local model = ItemModel.build(rbx, item, 4, roblox.CFrame.new(), {
					floors = 1,
					floorHeight = 12,
				})
				local samples = 0
				for _, d in model:GetDescendants() do
					samples += if Packs.isSample(id, d.Name) then 1 else 0
				end
				t.truthy(samples > 0, `{id}: enfeite não achado`)
				for _, pid in
					{
						"fashion_tshirt_m",
						"fashion_jeans_m",
						"fashion_dress_m",
						"fashion_sneakers_40",
					}
				do
					local product = Products.get(pid)
					local slots = GoodsLayout.rack(id, product, spec.units)
					t.eq(#slots, spec.units, `{id} {pid}`)
					local boxes = {}
					for i, s in slots do
						local w, h, d = s.w, s.h, s.d
						local y = s.y - s.h
						if not s.hang then
							w, h, d = GoodsLayout.fit(GoodsLayout.formOf(product), s)
							y = s.y
						end
						local b = { s.x - w / 2, s.x + w / 2, y, y + h, s.z - d / 2, s.z + d / 2 }
						t.truthy(
							b[1] >= -4 and b[2] <= 4 and b[3] >= 0.1 and b[5] >= -2 and b[6] <= 2,
							`{id} {pid} #{i}: fora do móvel`
						)
						for j, o in boxes do
							local hit = b[1] < o[2] - 0.001
								and o[1] < b[2] - 0.001
								and b[3] < o[4] - 0.001
								and o[3] < b[4] - 0.001
								and b[5] < o[6] - 0.001
								and o[5] < b[6] - 0.001
							t.falsy(hit, `{id} {pid}: {i} dentro de {j}`)
						end
						table.insert(boxes, b)
					end
				end
			end
		end)
	end)
end
