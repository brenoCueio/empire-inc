local roblox = require("@lune/roblox")
local City = require("../../src/shared/Config/City")
local CityBuilder = require("../../src/server/Core/CityBuilder")
local GameConfig = require("../../src/shared/Config/Game")
local Plots = require("../../src/shared/Config/Plots")

local rbx = {
	Instance = roblox.Instance,
	Vector3 = roblox.Vector3,
	CFrame = roblox.CFrame,
	Color3 = roblox.Color3,
	Enum = roblox.Enum,
	UDim2 = roblox.UDim2,
}

return function(t)
	t.describe("City (layout)", function()
		t.it("servidor cheio ainda deixa terrenos livres para expandir", function()
			local needed = GameConfig.MAX_PLAYERS * Plots.MAX_DEEDS
				+ GameConfig.MIN_FREE_LOTS_WHEN_FULL
			t.truthy(
				#City.slots() >= needed,
				`{#City.slots()} terrenos para {GameConfig.MAX_PLAYERS} jogadores (precisa {needed})`
			)
		end)

		t.it("tem 32 terrenos com ids únicos e uma praça", function()
			local slots = City.slots()
			t.eq(#slots, 32)
			local seen = {}
			for _, s in slots do
				t.falsy(seen[s.id], `id repetido {s.id}`)
				seen[s.id] = true
			end
			local plazas = 0
			for _, b in City.blocks() do
				if b.plaza then
					plazas += 1
				end
			end
			t.eq(plazas, 1)
		end)

		t.it("nenhum terreno sobrepõe outro", function()
			local slots = City.slots()
			for a = 1, #slots do
				for b = a + 1, #slots do
					local dx = math.abs(slots[a].x - slots[b].x)
					local dz = math.abs(slots[a].z - slots[b].z)
					t.truthy(
						dx >= City.LOT_SIZE or dz >= City.LOT_SIZE,
						`{slots[a].id} x {slots[b].id}`
					)
				end
			end
		end)

		t.it(
			"todo terreno fica dentro da área útil do quarteirão (fora da rua e da calçada)",
			function()
				local limit = City.BLOCK_SIZE / 2 - City.SIDEWALK
				for _, s in City.slots() do
					local block
					for _, b in City.blocks() do
						if b.id == s.blockId then
							block = b
						end
					end
					local cx, cz = City.blockCenter(block)
					t.truthy(math.abs(s.x - cx) + City.LOT_SIZE / 2 <= limit, `{s.id} em X`)
					t.truthy(math.abs(s.z - cz) + City.LOT_SIZE / 2 <= limit, `{s.id} em Z`)
				end
			end
		)

		t.it("a frente de cada terreno aponta para a avenida mais próxima", function()
			for _, s in City.slots() do
				local block
				for _, b in City.blocks() do
					if b.id == s.blockId then
						block = b
					end
				end
				local cx = City.blockCenter(block)
				t.eq(s.frontX, if s.x < cx then -1 else 1, s.id)
			end
		end)
	end)

	t.describe("CityBuilder (monta a cidade de verdade com a API do Roblox no Lune)", function()
		local game = roblox.Instance.new("DataModel")
		local workspace = game:GetService("Workspace")
		local ok, result = pcall(CityBuilder.build, rbx, City, workspace)

		t.it("monta sem erros", function()
			t.truthy(ok, tostring(result))
		end)

		if not ok then
			return
		end

		t.it("cria um modelo por terreno com placa e atributos", function()
			local n = 0
			for id, model in result.lots do
				n += 1
				t.eq(model:GetAttribute("SlotId"), id)
				t.eq(model:GetAttribute("OwnerUserId"), 0)
				t.truthy(model.PrimaryPart, `{id} sem PrimaryPart`)
				local board = model:FindFirstChild("SignBoard")
				t.truthy(board and board:FindFirstChild("Gui"), `{id} sem placa`)
			end
			t.eq(n, 32)
		end)

		t.it("tem um único ponto de spawn neutro", function()
			local spawns = 0
			for _, inst in workspace:GetDescendants() do
				if inst.ClassName == "SpawnLocation" then
					spawns += 1
					t.truthy(inst.Neutral)
				end
			end
			t.eq(spawns, 1)
		end)

		t.it("fica leve para celular (menos de 1.500 peças, todas ancoradas)", function()
			local parts = 0
			for _, inst in workspace:GetDescendants() do
				if inst:IsA("BasePart") then
					parts += 1
					t.truthy(inst.Anchored, inst:GetFullName())
				end
			end
			t.truthy(parts < 1500, `peças: {parts}`)
			print(`       (cidade com {parts} peças)`)
		end)
	end)
end
