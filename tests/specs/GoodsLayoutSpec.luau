--[[
	Mercadoria física (diretriz de realismo, R1): uma posição por unidade,
	50 -> 49 some exatamente uma, forma coerente por família.
]]
local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local GoodsLayout = require("../../src/shared/Logic/GoodsLayout")
local GoodsBuild = require("../../src/shared/Build/GoodsBuild")
local ItemModel = require("../../src/shared/Build/ItemModel")
local Catalog = require("../../src/shared/Config/Catalog")
local Assets = require("../../src/shared/Config/Assets")
local Products = require("../../src/shared/Config/Products")
local Store = require("../../src/shared/Config/Store")

local LEVELS = {
	{ y = 0.3, clear = 1.2, x0 = -3.5, x1 = 3.5, z0 = -1.4, z1 = 1.6 },
	{ y = 1.6, clear = 1.2, x0 = -3.5, x1 = 3.5, z0 = -1.4, z1 = 1.6 },
	{ y = 2.9, clear = 1.2, x0 = -3.5, x1 = 3.5, z0 = -1.4, z1 = 1.6 },
	{ y = 4.2, clear = 1.2, x0 = -3.5, x1 = 3.5, z0 = -1.4, z1 = 1.6 },
}

return function(t)
	t.describe("GoodsLayout (mercadoria nos expositores)", function()
		t.it("uma posição por unidade da capacidade, dentro das prateleiras", function()
			for _, cap in { 24, 40, 48, 50, 60 } do
				local slots = GoodsLayout.slots(LEVELS, cap, 1)
				t.eq(#slots, cap)
				for _, s in slots do
					t.truthy(
						s.x >= -3.5 and s.x <= 3.5 and s.z >= -1.4 and s.z <= 1.6,
						"posição fora"
					)
					local w, h, d = GoodsLayout.fit("bottle", s)
					t.truthy(w <= s.w and h <= s.h and d <= s.d, "unidade maior que a posição")
				end
			end
		end)

		t.it("com pouco estoque, todo nível mostra mercadoria na frente", function()
			local slots = GoodsLayout.slots(LEVELS, 48, 1)
			local seen, front = {}, slots[1].z
			for i = 1, 24 do
				seen[slots[i].y] = true
				t.eq(slots[i].z, front, "fila da frente primeiro")
			end
			for _, lv in LEVELS do
				t.truthy(seen[lv.y], `nível {lv.y} vazio com metade do estoque`)
			end
		end)

		t.it("gôndola de 2 seções: metade das posições em cada lado", function()
			local slots = GoodsLayout.slots(LEVELS, 96, 2)
			local left, right = 0, 0
			for _, s in slots do
				if s.section == 1 then
					left += 1
					t.truthy(s.x < 0, "seção 1 à esquerda")
				else
					right += 1
					t.truthy(s.x > 0, "seção 2 à direita")
				end
			end
			t.eq(left, 48)
			t.eq(right, 48)
		end)

		t.it("50 cheio, 49 some uma, 1 mostra a última, 0 vazio", function()
			t.eq(GoodsLayout.visible(50, 50, 50), 50)
			t.eq(GoodsLayout.visible(49, 50, 50), 49)
			t.eq(GoodsLayout.visible(35, 50, 50), 35)
			t.eq(GoodsLayout.visible(1, 50, 50), 1)
			t.eq(GoodsLayout.visible(0, 50, 50), 0)
			-- Capacidade maior que as posições: proporcional, nunca some antes de zerar.
			t.eq(GoodsLayout.visible(1, 200, 50), 1)
			t.eq(GoodsLayout.visible(200, 200, 50), 50)
		end)

		t.it("forma coerente por família", function()
			local cases = {
				{ { id = "x", family = "cola", category = "drinks" }, "can" },
				{ { id = "x", family = "mineral", category = "drinks" }, "bottle" },
				{ { id = "x", family = "chocolate_milk", category = "dairy" }, "carton" },
				{ { id = "x", family = "brown_rice", category = "grocery" }, "bag" },
				{ { id = "x", family = "butter_cookies", category = "grocery" }, "pack" },
				{ { id = "x", family = "corn_flakes", category = "grocery" }, "box" },
				{ { id = "x", family = "jam_strawberry", category = "grocery" }, "jar" },
				{ { id = "x", family = "tuna", category = "grocery" }, "can" },
				{ { id = "x", family = "bread_loaf", category = "grocery" }, "loaf" },
				{ { id = "x", family = "tomato", category = "produce" }, "fruit" },
				{ { id = "x", family = "greek_yogurt", category = "dairy" }, "tub" },
				{ { id = "x", family = "shampoo", category = "personal" }, "bottle" },
			}
			for _, c in cases do
				t.eq(GoodsLayout.formOf(c[1]), c[2], c[1].family)
			end
		end)

		t.it("todo produto de expositor desenhado tem forma conhecida", function()
			local seen = 0
			for _, p in Products.LIST do
				local kind = Store.ACCEPTS
				if
					kind
					and (p.display == "shelf" or p.display == "fridge" or p.display == "freezer")
				then
					local form = GoodsLayout.formOf(p)
					t.truthy(GoodsLayout.SHAPES[form] ~= nil, `{p.id} sem forma`)
					seen += 1
				end
			end
			t.truthy(seen > 50, "poucos produtos conferidos")
		end)

		-- QA 0bp: geladeira importada da Creator Store menor que a pegada
		-- deixava as latas no chão em volta dela. Toda unidade tem de cair
		-- dentro da caixa do móvel, com o item em qualquer giro.
		t.it("mercadoria fica dentro do modelo importado, também girado", function()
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
				if not entry then
					return nil
				end
				local path = `assets/{entry.category}/{entry.name}.rbxm`
				if not fs.isFile(path) then
					return nil
				end
				local list = roblox.deserializeModel(fs.readFile(path))
				return list[1]
			end
			local checked = 0
			for itemId, spec in Store.DISPLAYS do
				local item = Catalog.get(itemId)
				local kind = (spec :: any).kind
				if
					item
					and item.asset
					and (kind == "shelf" or kind == "fridge" or kind == "bakery")
				then
					for r = 0, 1 do
						local base = roblox.CFrame.new(30, 0, -20)
							* roblox.CFrame.Angles(0, r * math.pi / 2, 0)
						local model = ItemModel.build(
							rbx,
							item,
							4,
							base,
							{ floors = 1, floorHeight = 12, assets = load }
						)
						local asset = model:FindFirstChild("Asset")
						if asset then
							checked += 1
							local root = model.PrimaryPart
							local center, size = ItemModel.worldBounds(rbx, asset)
							local rel = root.CFrame:ToObjectSpace(roblox.CFrame.new(center))
							local levels = GoodsBuild.levels(rbx, model)
							t.truthy(#levels > 0, `{itemId}: sem níveis`)
							local slots = GoodsLayout.slots(
								levels,
								(spec :: any).units,
								(spec :: any).sections or 1
							)
							for _, slot in slots do
								local dx = math.abs(slot.x - rel.Position.X)
								local dz = math.abs(slot.z - rel.Position.Z)
								local half = math.max(size.X, size.Z) / 2 + 0.01
								t.truthy(
									dx <= half
										and dz <= half
										and slot.y >= rel.Position.Y - size.Y / 2 + 0.2,
									`{itemId} r={r}: unidade fora do móvel ({slot.x}, {slot.y}, {slot.z})`
								)
							end
						end
					end
				end
			end
			t.truthy(checked >= 4, `poucos modelos importados conferidos ({checked})`)
		end)

		t.it("produtos do modelo importado são reconhecidos para sumir", function()
			local cases =
				{ { "SodaFridge", "Bloxy cola", 20 }, { "FridgeMilk", "Milk Carton", 20 } }
			for _, c in cases do
				local model =
					roblox.deserializeModel(fs.readFile(`assets/Furniture/{c[1]}.rbxm`))[1]
				local rbx = { CFrame = roblox.CFrame, Vector3 = roblox.Vector3 }
				local _, size = ItemModel.worldBounds(rbx :: any, model)
				local found = GoodsBuild.assetGoods(model, size)
				local named = 0
				for _, d in found do
					t.truthy(
						not string.find(string.lower(d.Name), "hinge"),
						`{c[1]}: dobradiça escondida`
					)
					t.truthy(
						not string.find(string.lower(d.Name), "label"),
						`{c[1]}: etiqueta escondida`
					)
					if d.Name == c[2] then
						named += 1
					end
				end
				t.eq(named, c[3], `{c[1]}: produtos do modelo`)
			end
		end)
	end)
end
