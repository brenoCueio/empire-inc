--[[
	Desempenho: servidor cheio (10 jogadores) com os 10 territórios no
	limite de itens. Monta a cidade e todos os itens com a API do Roblox no
	Lune e confere o total de peças contra o orçamento do GDD.
]]
local roblox = require("@lune/roblox")
local Catalog = require("../../src/shared/Config/Catalog")
local City = require("../../src/shared/Config/City")
local Estate = require("../../src/shared/Config/Estate")
local GameConfig = require("../../src/shared/Config/Game")
local CityBuilder = require("../../src/server/Core/CityBuilder")
local ItemModel = require("../../src/shared/Build/ItemModel")

local rbx = {
	Instance = roblox.Instance,
	Vector3 = roblox.Vector3,
	CFrame = roblox.CFrame,
	Color3 = roblox.Color3,
	Enum = roblox.Enum,
	UDim2 = roblox.UDim2,
}

-- Orçamento total de peças com o servidor cheio (servidor; o cliente só
-- recebe o que está perto por causa do StreamingEnabled).
local PART_BUDGET = 90_000

-- Mistura típica de uma loja grande: pisos, paredes, móveis e decoração.
local MIX = {
	"floor_wood",
	"floor_tile",
	"wall",
	"wall_window",
	"wall",
	"wall_door",
	"shelf",
	"counter",
	"fridge",
	"table",
	"chair",
	"plant",
	"lamp",
	"half_wall",
}

return function(t)
	t.describe("Desempenho (10 territórios cheios)", function()
		local game = roblox.Instance.new("DataModel")
		local workspace = game:GetService("Workspace")
		local started = os.clock()
		local city = CityBuilder.build(rbx, City, Estate, workspace)
		local cityParts = 0
		for _, d in workspace:GetDescendants() do
			if d:IsA("BasePart") then
				cityParts += 1
			end
		end

		local itemParts = 0
		local items = 0
		local n = Estate.gridCells()
		for _, model in city.territories do
			local folder = model:FindFirstChild("Items")
			for k = 0, Estate.MAX_ITEMS - 1 do
				local item = Catalog.get(MIX[k % #MIX + 1])
				local x, z = k % n, k // n
				local m =
					ItemModel.build(rbx, item, Estate.CELL, roblox.CFrame.new(x * 4, 1, z * 4), {})
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") then
						itemParts += 1
					end
				end
				m.Parent = folder
				items += 1
			end
		end
		local elapsed = os.clock() - started
		local total = cityParts + itemParts

		t.it(
			`servidor com {GameConfig.MAX_PLAYERS} territórios no limite fica dentro do orçamento`,
			function()
				t.eq(items, GameConfig.MAX_PLAYERS * Estate.MAX_ITEMS)
				t.truthy(total <= PART_BUDGET, `total de peças {total} > {PART_BUDGET}`)
				print(
					`       (cidade {cityParts} + itens {itemParts} = {total} peças; {items} itens; {string.format(
						"%.1f",
						elapsed
					)} s no Lune)`
				)
			end
		)

		t.it("um território cheio cabe no raio de streaming do jogador", function()
			local perTerritory = itemParts / GameConfig.MAX_PLAYERS
			t.truthy(perTerritory <= 8_000, `peças por território {perTerritory}`)
		end)
	end)
end
