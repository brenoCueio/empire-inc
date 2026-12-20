--!strict
--[[
	CityBuilder: desenha a cidade a partir de Shared.Config.City.

	Tudo é feito com peças simples criadas por código (sem modelos de terceiros),
	o que mantém o mapa original, versionado no Git e leve para celular.

	As APIs do Roblox (Instance, Vector3, CFrame, Color3, Enum) são INJETADAS
	em `rbx`, para que o Lune consiga montar a cidade nos testes automáticos.
]]

local CityBuilder = {}

export type Rbx = {
	Instance: any,
	Vector3: any,
	CFrame: any,
	Color3: any,
	Enum: any,
	UDim2: any,
}

export type Result = {
	root: any,
	lots: { [string]: any },
	spawn: any,
	partCount: number,
}

local PALETTE = {
	grass = { 98, 164, 84 },
	plazaGrass = { 110, 178, 92 },
	asphalt = { 52, 55, 62 },
	roadLine = { 240, 240, 232 },
	sidewalk = { 200, 198, 190 },
	curb = { 160, 158, 150 },
	lotPad = { 226, 220, 204 },
	lotBorder = { 255, 196, 61 }, -- dourado da marca Empire Inc.
	signBoard = { 24, 32, 56 },
	signPost = { 70, 74, 84 },
	trunk = { 110, 78, 52 },
	leaves = { 64, 140, 72 },
	lampPost = { 60, 64, 72 },
	lampGlow = { 255, 236, 190 },
	fountain = { 210, 214, 220 },
	water = { 86, 170, 230 },
	bench = { 150, 104, 64 },
	logo = { 255, 196, 61 },
}

function CityBuilder.build(rbx: Rbx, City: any, parent: any): Result
	local count = 0

	local function color(rgb: { number }): any
		return rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	end

	local function folder(name: string, p: any): any
		local f = rbx.Instance.new("Folder")
		f.Name = name
		f.Parent = p
		return f
	end

	local function part(
		p: any,
		name: string,
		size: any,
		cframe: any,
		rgb: { number },
		material: any?,
		className: string?
	): any
		local inst = rbx.Instance.new(className or "Part")
		inst.Name = name
		inst.Anchored = true
		inst.Size = size
		inst.CFrame = cframe
		inst.Color = color(rgb)
		inst.Material = material or rbx.Enum.Material.SmoothPlastic
		inst.TopSurface = rbx.Enum.SurfaceType.Smooth
		inst.BottomSurface = rbx.Enum.SurfaceType.Smooth
		inst.Parent = p
		count += 1
		return inst
	end

	local function v3(x: number, y: number, z: number): any
		return rbx.Vector3.new(x, y, z)
	end

	local function at(x: number, y: number, z: number): any
		return rbx.CFrame.new(x, y, z)
	end

	local root = folder("City", parent)
	local groundY = City.GROUND_Y
	local extent = City.EXTENT

	-- Chão
	local ground = folder("Ground", root)
	part(
		ground,
		"Grass",
		v3(extent + 240, 2, extent + 240),
		at(0, groundY - 1, 0),
		PALETTE.grass,
		rbx.Enum.Material.Grass
	)

	-- Avenidas (asfalto + faixas tracejadas)
	local roads = folder("Roads", root)
	local roadY = groundY + 0.1
	for _, line in City.roadLines() do
		part(
			roads,
			"RoadX",
			v3(extent, 0.2, City.ROAD_WIDTH),
			at(0, roadY, line),
			PALETTE.asphalt,
			rbx.Enum.Material.Asphalt
		)
		part(
			roads,
			"RoadZ",
			v3(City.ROAD_WIDTH, 0.2, extent),
			at(line, roadY, 0),
			PALETTE.asphalt,
			rbx.Enum.Material.Asphalt
		)
	end
	local dash, step = 8, 20
	for _, line in City.roadLines() do
		local pos = -extent / 2 + step / 2
		while pos < extent / 2 do
			-- Não desenha faixa dentro dos cruzamentos.
			local inCrossing = false
			for _, other in City.roadLines() do
				if math.abs(pos - other) < City.ROAD_WIDTH / 2 + dash then
					inCrossing = true
					break
				end
			end
			if not inCrossing then
				part(
					roads,
					"LineX",
					v3(dash, 0.05, 0.8),
					at(pos, roadY + 0.12, line),
					PALETTE.roadLine
				)
				part(
					roads,
					"LineZ",
					v3(0.8, 0.05, dash),
					at(line, roadY + 0.12, pos),
					PALETTE.roadLine
				)
			end
			pos += step
		end
	end

	-- Quarteirões (calçada) e decoração
	local blocksFolder = folder("Blocks", root)
	local decor = folder("Decor", root)
	local blockTop = groundY + 0.6

	local function tree(x: number, z: number)
		part(
			decor,
			"Trunk",
			v3(1.6, 8, 1.6),
			at(x, blockTop + 4, z),
			PALETTE.trunk,
			rbx.Enum.Material.Wood
		)
		local leaves = part(
			decor,
			"Leaves",
			v3(9, 9, 9),
			at(x, blockTop + 10, z),
			PALETTE.leaves,
			rbx.Enum.Material.Grass
		)
		leaves.Shape = rbx.Enum.PartType.Ball
	end

	local function lamp(x: number, z: number)
		part(
			decor,
			"LampPost",
			v3(0.8, 14, 0.8),
			at(x, blockTop + 7, z),
			PALETTE.lampPost,
			rbx.Enum.Material.Metal
		)
		local head = part(
			decor,
			"LampHead",
			v3(2.4, 1, 2.4),
			at(x, blockTop + 14.5, z),
			PALETTE.lampGlow,
			rbx.Enum.Material.Neon
		)
		local light = rbx.Instance.new("PointLight")
		light.Range = 28
		light.Brightness = 1.2
		light.Color = color(PALETTE.lampGlow)
		light.Parent = head
	end

	local half = City.BLOCK_SIZE / 2
	for _, block in City.blocks() do
		local cx, cz = City.blockCenter(block)
		local slab = part(
			blocksFolder,
			`Block{block.id}`,
			v3(City.BLOCK_SIZE, 1.2, City.BLOCK_SIZE),
			at(cx, groundY, cz),
			PALETTE.sidewalk,
			rbx.Enum.Material.Concrete
		)
		slab:SetAttribute("District", block.district or "Praca")
		-- Árvores e postes nos cantos de cada quarteirão
		local corner = half - City.SIDEWALK / 2
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				if block.plaza then
					tree(cx + sx * (corner - 6), cz + sz * (corner - 6))
				else
					lamp(cx + sx * corner, cz + sz * corner)
				end
			end
		end
	end

	-- Praça central: gramado, fonte, bancos, logotipo e spawn
	local plaza = folder("Plaza", root)
	local inner = City.BLOCK_SIZE - 2 * City.SIDEWALK
	part(
		plaza,
		"Lawn",
		v3(inner, 0.2, inner),
		at(0, blockTop + 0.1, 0),
		PALETTE.plazaGrass,
		rbx.Enum.Material.Grass
	)
	local basin = part(
		plaza,
		"FountainBasin",
		v3(3, 22, 22),
		at(0, blockTop + 1.5, 0) * rbx.CFrame.Angles(0, 0, math.rad(90)),
		PALETTE.fountain,
		rbx.Enum.Material.Marble
	)
	basin.Shape = rbx.Enum.PartType.Cylinder
	local water = part(
		plaza,
		"FountainWater",
		v3(0.4, 19, 19),
		at(0, blockTop + 2.9, 0) * rbx.CFrame.Angles(0, 0, math.rad(90)),
		PALETTE.water,
		rbx.Enum.Material.Glass
	)
	water.Shape = rbx.Enum.PartType.Cylinder
	water.Transparency = 0.25
	local column = part(
		plaza,
		"FountainColumn",
		v3(8, 3, 3),
		at(0, blockTop + 6, 0) * rbx.CFrame.Angles(0, 0, math.rad(90)),
		PALETTE.fountain,
		rbx.Enum.Material.Marble
	)
	column.Shape = rbx.Enum.PartType.Cylinder

	for _, sx in { -1, 1 } do
		part(
			plaza,
			"BenchSeat",
			v3(10, 0.6, 3),
			at(sx * 22, blockTop + 1.8, 0) * rbx.CFrame.Angles(0, math.rad(90), 0),
			PALETTE.bench,
			rbx.Enum.Material.Wood
		)
		part(
			plaza,
			"BenchBack",
			v3(10, 2.5, 0.5),
			at(sx * 23.5, blockTop + 3, 0) * rbx.CFrame.Angles(0, math.rad(90), 0),
			PALETTE.bench,
			rbx.Enum.Material.Wood
		)
	end

	-- Totem com o nome do jogo
	local totem = part(
		plaza,
		"LogoTotem",
		v3(18, 8, 1.5),
		at(0, blockTop + 4.2, -30),
		PALETTE.signBoard,
		rbx.Enum.Material.SmoothPlastic
	)
	local logoGui = rbx.Instance.new("SurfaceGui")
	logoGui.Name = "Logo"
	logoGui.Face = rbx.Enum.NormalId.Back
	logoGui.SizingMode = rbx.Enum.SurfaceGuiSizingMode.PixelsPerStud
	logoGui.PixelsPerStud = 40
	logoGui.Parent = totem
	local logoText = rbx.Instance.new("TextLabel")
	logoText.Name = "Title"
	logoText.Size = rbx.UDim2.fromScale(1, 1)
	logoText.BackgroundTransparency = 1
	logoText.Text = "EMPIRE INC."
	logoText.TextScaled = true
	logoText.Font = rbx.Enum.Font.GothamBlack
	logoText.TextColor3 = color(PALETTE.logo)
	logoText.Parent = logoGui

	local spawn = rbx.Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Size = v3(12, 1, 12)
	spawn.CFrame = at(0, blockTop + 0.5, 22)
	spawn.Color = color(PALETTE.sidewalk)
	spawn.Material = rbx.Enum.Material.Concrete
	spawn.Neutral = true
	spawn.Duration = 0 -- sem campo de força
	spawn.Parent = plaza
	count += 1

	-- Terrenos
	local lotsFolder = folder("Lots", root)
	local lots: { [string]: any } = {}
	local lotY = blockTop + 0.2
	local L = City.LOT_SIZE
	for _, slot in City.slots() do
		local model = rbx.Instance.new("Model")
		model.Name = slot.id
		model:SetAttribute("SlotId", slot.id)
		model:SetAttribute("District", slot.district)
		model:SetAttribute("Size", slot.size)
		model:SetAttribute("OwnerUserId", 0)
		model:SetAttribute("OwnerName", "")
		model.Parent = lotsFolder

		local pad = part(
			model,
			"Pad",
			v3(L, 0.4, L),
			at(slot.x, lotY, slot.z),
			PALETTE.lotPad,
			rbx.Enum.Material.Concrete
		)
		model.PrimaryPart = pad

		-- Moldura dourada
		local t = 0.6
		part(
			model,
			"BorderN",
			v3(L, 0.5, t),
			at(slot.x, lotY + 0.1, slot.z - L / 2 + t / 2),
			PALETTE.lotBorder,
			rbx.Enum.Material.Neon
		)
		part(
			model,
			"BorderS",
			v3(L, 0.5, t),
			at(slot.x, lotY + 0.1, slot.z + L / 2 - t / 2),
			PALETTE.lotBorder,
			rbx.Enum.Material.Neon
		)
		part(
			model,
			"BorderW",
			v3(t, 0.5, L),
			at(slot.x - L / 2 + t / 2, lotY + 0.1, slot.z),
			PALETTE.lotBorder,
			rbx.Enum.Material.Neon
		)
		part(
			model,
			"BorderE",
			v3(t, 0.5, L),
			at(slot.x + L / 2 - t / 2, lotY + 0.1, slot.z),
			PALETTE.lotBorder,
			rbx.Enum.Material.Neon
		)

		-- Placa na frente, virada para a avenida
		local signX = slot.x + slot.frontX * (L / 2 - 3)
		local signZ = slot.z - L / 2 + 8
		local signPos = v3(signX, lotY + 6, signZ)
		local facing = v3(signX + slot.frontX, lotY + 6, signZ)
		part(
			model,
			"SignPost",
			v3(0.6, 6, 0.6),
			at(signX, lotY + 3, signZ),
			PALETTE.signPost,
			rbx.Enum.Material.Metal
		)
		local board = part(
			model,
			"SignBoard",
			v3(9, 5, 0.4),
			rbx.CFrame.lookAt(signPos, facing),
			PALETTE.signBoard
		)
		local gui = rbx.Instance.new("SurfaceGui")
		gui.Name = "Gui"
		gui.Face = rbx.Enum.NormalId.Front
		gui.SizingMode = rbx.Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 30
		gui.Parent = board
		local layout = {
			{ name = "Title", y = 0.05, h = 0.4, text = "", textColor = PALETTE.logo },
			{ name = "Subtitle", y = 0.5, h = 0.25, text = "", textColor = { 255, 255, 255 } },
			{ name = "Footer", y = 0.77, h = 0.18, text = slot.id, textColor = { 170, 178, 196 } },
		}
		for _, entry in layout do
			local label = rbx.Instance.new("TextLabel")
			label.Name = entry.name
			label.Position = rbx.UDim2.fromScale(0.05, entry.y)
			label.Size = rbx.UDim2.fromScale(0.9, entry.h)
			label.BackgroundTransparency = 1
			label.Text = entry.text
			label.TextScaled = true
			label.Font = rbx.Enum.Font.GothamBold
			label.TextColor3 = color(entry.textColor)
			label.Parent = gui
		end

		lots[slot.id] = model
	end

	return { root = root, lots = lots, spawn = spawn, partCount = count }
end

return CityBuilder
