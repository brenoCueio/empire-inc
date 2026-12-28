local roblox = require("@lune/roblox")
local City = require("../../src/shared/Config/City")
local Estate = require("../../src/shared/Config/Estate")
local GameConfig = require("../../src/shared/Config/Game")
local Strings = require("../../src/shared/Localization/Strings")
local CityBuilder = require("../../src/server/Core/CityBuilder")
local TerrainBuilder = require("../../src/server/Core/TerrainBuilder")

local rbx = {
	Instance = roblox.Instance,
	Vector3 = roblox.Vector3,
	CFrame = roblox.CFrame,
	Color3 = roblox.Color3,
	Enum = roblox.Enum,
	UDim2 = roblox.UDim2,
}

type Rect = { name: string, kind: string, x0: number, z0: number, x1: number, z1: number }

local function rects(): { Rect }
	local list: { Rect } = {}
	local function add(name: string, kind: string, x: number, z: number, w: number, d: number)
		table.insert(list, {
			name = name,
			kind = kind,
			x0 = x - w / 2,
			z0 = z - d / 2,
			x1 = x + w / 2,
			z1 = z + d / 2,
		})
	end
	for _, t in City.territories() do
		add(t.id, "territory", t.x, t.z, City.BLOCK_SIZE, City.BLOCK_SIZE)
	end
	for _, l in City.LANDMARKS do
		add(l.id, "landmark", l.x, l.z, l.w, l.d)
	end
	for i, h in City.HOUSES do
		add(`house{i}`, "house", h.x, h.z, City.HOUSE_SIZE, City.HOUSE_SIZE)
	end
	for i, m in City.MOUNTAINS do
		add(`mountain{i}`, "relief", m.x, m.z, m.size, m.size)
	end
	for i, m in City.HILLS do
		add(`hill{i}`, "relief", m.x, m.z, m.size, m.size)
	end
	add("plaza", "plaza", 0, 0, City.PLAZA_SIZE, City.PLAZA_SIZE)
	return list
end

local function overlap(a: Rect, b: Rect, margin: number): boolean
	return a.x0 < b.x1 + margin
		and b.x0 < a.x1 + margin
		and a.z0 < b.z1 + margin
		and b.z0 < a.z1 + margin
end

return function(t)
	t.describe("City (planta da Empire City)", function()
		t.it("tem 10 territórios com ids e números únicos, um por jogador", function()
			local list = City.territories()
			t.eq(#list, 10)
			t.truthy(
				#list >= GameConfig.MAX_PLAYERS,
				"precisa de um território por jogador do servidor"
			)
			local ids, numbers = {}, {}
			for _, terr in list do
				t.falsy(ids[terr.id], `id repetido {terr.id}`)
				t.falsy(numbers[terr.number], `número repetido {terr.number}`)
				ids[terr.id], numbers[terr.number] = true, true
			end
		end)

		t.it(
			"território tem o mesmo tamanho da grade de parcelas (80 × 80, 400 × 400)",
			function()
				t.eq(Estate.PARCEL_CELLS * Estate.CELL, 80)
				t.eq(Estate.sizeStuds(), 400)
				t.eq(City.TERRITORY, Estate.sizeStuds())
			end
		)

		t.it("nada se sobrepõe (territórios, prédios, casas, praça, relevo)", function()
			local list = rects()
			for i = 1, #list do
				for j = i + 1, #list do
					local a, b = list[i], list[j]
					local bothRelief = a.kind == "relief" and b.kind == "relief"
					local margin = if a.kind == "relief" or b.kind == "relief" then 0 else 10
					if not bothRelief then
						t.falsy(overlap(a, b, margin), `{a.name} sobrepõe {b.name}`)
					end
				end
			end
		end)

		t.it("ruas não passam por cima de territórios, prédios, casas ou relevo", function()
			local list = rects()
			for _, road in City.ROADS do
				for _, p in City.roadPath(road) do
					for _, r in list do
						if r.kind ~= "plaza" then
							local dx = math.max(r.x0 - p[1], 0, p[1] - r.x1)
							local dz = math.max(r.z0 - p[2], 0, p[2] - r.z1)
							local d = math.sqrt(dx * dx + dz * dz)
							t.truthy(d >= City.ROAD_WIDTH / 2 + 4, `{road.id} passa por {r.name}`)
						end
					end
				end
			end
		end)

		t.it("tudo fica dentro do mapa (relevo pode passar da borda, como moldura)", function()
			local half = City.MAP_SIZE / 2
			for _, r in rects() do
				local inside = r.x0 >= -half and r.x1 <= half and r.z0 >= -half and r.z1 <= half
				if r.kind == "relief" then
					local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
					inside = math.abs(cx) <= half and math.abs(cz) <= half
				end
				t.truthy(inside, `{r.name} fora do mapa`)
			end
		end)

		t.it("bairros com nome único; territórios e prédios caem em bairros variados", function()
			local ids, seen = {}, {}
			for _, n in City.NEIGHBORHOODS do
				t.falsy(ids[n.id], n.id)
				ids[n.id] = true
			end
			for _, terr in City.territories() do
				seen[City.neighborhoodAt(terr.x, terr.z).id] = true
			end
			local count = 0
			for _ in seen do
				count += 1
			end
			t.truthy(count >= 5, `só {count} bairros com terrenos`)
			local addrs = {}
			for _, l in City.LANDMARKS do
				local a = City.landmarkAddress(l)
				t.truthy(string.find(a, ", %d+$") ~= nil, a)
				t.falsy(addrs[a], `endereço repetido {a}`)
				addrs[a] = true
			end
		end)

		t.it("todo território tem acesso por uma rua e endereço único", function()
			local seen = {}
			for _, terr in City.territories() do
				t.truthy(City.roadById(terr.roadId), `{terr.id} sem rua`)
				t.truthy(
					terr.driveLength >= 0 and terr.driveLength <= 400,
					`{terr.id} acesso de {terr.driveLength}`
				)
				t.truthy(
					math.abs(terr.faceX) + math.abs(terr.faceZ) == 1,
					`{terr.id} frente inválida`
				)
				local address = City.address(terr)
				t.truthy(string.match(address, "^.+, %d+$"), address)
				t.falsy(seen[address], `endereço repetido {address}`)
				seen[address] = true
			end
		end)

		t.it("ruas de expansão chegam até a borda do mapa", function()
			local half = City.MAP_SIZE / 2
			for _, road in City.ROADS do
				if road.futureExpansion then
					local last = road.points[#road.points]
					local edge = math.max(math.abs(last[1]), math.abs(last[2]))
					t.truthy(edge >= half - 300, `{road.id} termina longe da borda`)
				end
			end
		end)

		t.it("moldura local: parcela do meio no centro, fileira 0 encostada na rua", function()
			local size = Estate.PARCEL_CELLS * Estate.CELL
			for _, terr in City.territories() do
				local x, z = City.parcelCenter(terr, 2, 2, Estate)
				t.truthy(math.abs(x - terr.x) < 1e-6 and math.abs(z - terr.z) < 1e-6, terr.id)
				-- A parcela inicial (2,0) fica do lado da entrada (rua).
				local fx, fz = City.parcelCenter(terr, Estate.START_PX, Estate.START_PZ, Estate)
				local ex, ez = City.entrance(terr)
				local toEntrance = math.sqrt((fx - ex) ^ 2 + (fz - ez) ^ 2)
				t.truthy(toEntrance < size, `{terr.id}: parcela inicial longe da rua`)
				-- Ida e volta local <-> mundo.
				local wx, wz = City.localToWorld(terr, 13, 271)
				local lx, lz = City.worldToLocal(terr, wx, wz)
				t.truthy(math.abs(lx - 13) < 1e-6 and math.abs(lz - 271) < 1e-6, terr.id)
				-- O giro leva o -Z local para a frente.
				local yaw = City.yaw(terr)
				t.truthy(math.abs(-math.sin(yaw) - terr.faceX) < 1e-6, terr.id)
				t.truthy(math.abs(-math.cos(yaw) - terr.faceZ) < 1e-6, terr.id)
			end
		end)
		t.it("funcionários nascem separados e no lado de entrada", function()
			for _, terr in City.territories() do
				local spots = {}
				for role = 1, 3 do
					for index = 1, 4 do
						local x, z = City.staffSpawn(terr, role, index)
						local _, localZ = City.worldToLocal(terr, x, z)
						t.truthy(localZ < 0, "nasce na calçada da frente")
						for _, other in spots do
							local distance = math.sqrt((x - other.x) ^ 2 + (z - other.z) ^ 2)
							t.truthy(distance >= 4, "pontos não se sobrepõem")
						end
						table.insert(spots, { x = x, z = z })
					end
				end
			end
		end)
	end)

	t.describe("CityBuilder (monta a cidade de verdade com a API do Roblox no Lune)", function()
		local game = roblox.Instance.new("DataModel")
		local workspace = game:GetService("Workspace")
		local ok, result = pcall(CityBuilder.build, rbx, City, Estate, workspace)

		t.it("monta sem erros", function()
			t.truthy(ok, tostring(result))
		end)

		if not ok then
			return
		end

		t.it("cria um modelo por território com 25 parcelas, Items e placa", function()
			local n = 0
			for id, model in result.territories do
				n += 1
				t.eq(model:GetAttribute("TerritoryId"), id)
				t.eq(model:GetAttribute("OwnerUserId"), 0)
				t.truthy(model.PrimaryPart, `{id} sem PrimaryPart`)
				t.truthy(model:FindFirstChild("Items"), `{id} sem Items`)
				local parcels = model:FindFirstChild("Parcels")
				t.eq(#parcels:GetChildren(), Estate.PARCELS * Estate.PARCELS)
				for _, tile in parcels:GetChildren() do
					t.truthy(
						tile:GetAttribute("Px") ~= nil and tile:GetAttribute("Pz") ~= nil,
						tile.Name
					)
				end
				local board = model:FindFirstChild("SignBoard")
				local gui = board and board:FindFirstChild("Gui")
				t.truthy(
					gui and gui:FindFirstChild("Title") and gui:FindFirstChild("Footer"),
					`{id} sem placa`
				)
			end
			t.eq(n, 10)
		end)

		t.it("placas de rua, de bairro e de endereço nos prédios públicos", function()
			local city = workspace:FindFirstChild("City")
			local signs = city and city:FindFirstChild("StreetSigns")
			t.truthy(signs, "sem pasta StreetSigns")
			local streets, districts, names = 0, 0, {}
			for _, inst in signs:GetChildren() do
				if inst.Name == "StreetSign" then
					streets += 1
					names[inst:GetAttribute("TextArg")] = true
				elseif inst.Name == "DistrictSign" then
					districts += 1
				end
			end
			for _, road in City.ROADS do
				t.truthy(names[road.name], `rua sem placa: {road.name}`)
			end
			t.truthy(streets >= #City.ROADS * 2, tostring(streets))
			t.eq(districts, #City.NEIGHBORHOODS)
			for _, l in City.LANDMARKS do
				local model = city.Landmarks:FindFirstChild(l.id)
				local plate = model and model:FindFirstChild("AddressPlate")
				t.truthy(plate and plate:GetAttribute("TextArg") == City.landmarkAddress(l), l.id)
			end
		end)

		t.it("toda placa com TextKey tem texto nos dois idiomas", function()
			for _, inst in workspace:GetDescendants() do
				local key = inst:GetAttribute("TextKey")
				if key then
					t.truthy(
						Strings.TABLES["pt-br"][key] and Strings.TABLES.en[key],
						`sem texto: {key}`
					)
				end
			end
		end)

		t.it("nenhuma peça passa de 2048 studs por eixo (limite do Roblox)", function()
			for _, inst in workspace:GetDescendants() do
				if inst:IsA("BasePart") then
					local s = inst.Size
					t.truthy(
						s.X <= City.MAX_PART_SIZE
							and s.Y <= City.MAX_PART_SIZE
							and s.Z <= City.MAX_PART_SIZE,
						`{inst:GetFullName()} grande demais: {s}`
					)
				end
			end
		end)

		t.it("placas têm texto dos dois lados (frente e verso)", function()
			for _, inst in workspace:GetDescendants() do
				if inst:GetAttribute("TextKey") or inst.Name == "SignBoard" then
					t.truthy(
						inst:FindFirstChild("Gui") and inst:FindFirstChild("GuiBack"),
						inst:GetFullName()
					)
				end
			end
		end)

		t.it("tem um único ponto de spawn neutro, na praça", function()
			local spawns = 0
			for _, inst in workspace:GetDescendants() do
				if inst.ClassName == "SpawnLocation" then
					spawns += 1
					t.truthy(inst.Neutral)
					t.truthy(math.abs(inst.CFrame.Position.X) < City.PLAZA_SIZE / 2)
				end
			end
			t.eq(spawns, 1)
		end)

		t.it("cidade leve: todas as peças ancoradas e menos de 12.000 peças", function()
			local parts = 0
			for _, inst in workspace:GetDescendants() do
				if inst:IsA("BasePart") then
					parts += 1
					t.truthy(inst.Anchored, inst:GetFullName())
				end
			end
			t.truthy(parts < 12000, `peças: {parts}`)
			print(`       (cidade com {parts} peças)`)
		end)

		t.it("relevo: montanhas e colinas viram chamadas no Terrain", function()
			local calls = {}
			local terrain = {
				FillCylinder = function(_, cf, h, r, mat)
					table.insert(calls, { "cyl", cf, h, r, mat })
				end,
				FillBall = function(_, center, r, mat)
					table.insert(calls, { "ball", center, r, mat })
				end,
			}
			local n = TerrainBuilder.build(rbx, terrain, City)
			t.eq(n, #calls)
			t.eq(n, #City.MOUNTAINS * 14 + #City.HILLS)
		end)
	end)
end
