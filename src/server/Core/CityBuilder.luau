--!strict
--[[
	CityBuilder: desenha a Empire City a partir da planta (Shared.Config.City).

	Tudo é feito com peças simples criadas por código, num estilo próprio
	(cores suaves, formas limpas), sem modelos de terceiros. Montanhas e
	colinas usam o Terrain (ver TerrainBuilder).

	As APIs do Roblox (Instance, Vector3, CFrame, Color3, Enum, UDim2) são
	INJETADAS em `rbx`, para que o Lune monte a cidade nos testes.

	Pastas criadas em `parent`:
	  City/Ground, Roads, StreetLights, Trees, Plaza, Landmarks, Houses, Territories
	Textos das placas ficam vazios com o atributo TextKey; o cliente escreve
	no idioma do jogador.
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
	territories: { [string]: any },
	spawn: any,
	partCount: number,
}

local PALETTE = {
	grass = { 112, 170, 92 },
	plazaGrass = { 120, 184, 98 },
	asphalt = { 58, 61, 70 },
	roadLine = { 245, 240, 225 },
	sidewalk = { 214, 210, 200 },
	parcelWild = { 104, 160, 86 },
	drive = { 76, 80, 90 },
	gold = { 255, 196, 61 }, -- dourado da marca Empire Tycoon Inc.
	navy = { 24, 32, 56 },
	signPost = { 70, 74, 84 },
	trunk = { 112, 82, 58 },
	leaves = { 74, 150, 80 },
	leavesLight = { 120, 184, 90 },
	bush = { 86, 156, 78 },
	lampPost = { 58, 62, 72 },
	lampGlow = { 255, 232, 180 },
	marble = { 236, 234, 228 },
	water = { 90, 176, 232 },
	wood = { 150, 104, 64 },
	barrierA = { 255, 140, 40 },
	barrierB = { 250, 250, 250 },
	glass = { 160, 205, 235 },
	roofs = { { 190, 92, 72 }, { 74, 92, 132 }, { 96, 104, 112 } },
	walls = { { 246, 236, 214 }, { 222, 236, 244 }, { 238, 222, 226 } },
}

-- assets (opcional): tenta colocar um asset da biblioteca interna; se
-- devolver false, o modelo procedural é usado (ver Build/AssetLibrary).
function CityBuilder.build(
	rbx: Rbx,
	City: any,
	Estate: any,
	parent: any,
	assets: ((
		key: string,
		base: any,
		height: number,
		parent: any,
		fit: number?
	) -> boolean)?
): Result
	local count = 0
	local Mat = rbx.Enum.Material

	local function color(rgb: { number }): any
		return rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	end

	local function folder(name: string, p: any): any
		local f = rbx.Instance.new("Folder")
		f.Name = name
		f.Parent = p
		return f
	end

	local function v3(x: number, y: number, z: number): any
		return rbx.Vector3.new(x, y, z)
	end

	local function at(x: number, y: number, z: number): any
		return rbx.CFrame.new(x, y, z)
	end

	local function part(
		p: any,
		name: string,
		size: any,
		cframe: any,
		rgb: { number },
		material: any?
	): any
		local inst = rbx.Instance.new("Part")
		inst.Name = name
		inst.Anchored = true
		inst.Size = size
		inst.CFrame = cframe
		inst.Color = color(rgb)
		inst.Material = material or Mat.SmoothPlastic
		inst.TopSurface = rbx.Enum.SurfaceType.Smooth
		inst.BottomSurface = rbx.Enum.SurfaceType.Smooth
		inst.Parent = p
		count += 1
		return inst
	end

	-- Disco (cilindro deitado) para juntar trechos de rua sem frestas.
	local function disc(
		p: any,
		name: string,
		diameter: number,
		h: number,
		x: number,
		y: number,
		z: number,
		rgb,
		mat
	)
		local d = part(
			p,
			name,
			v3(h, diameter, diameter),
			at(x, y, z) * rbx.CFrame.Angles(0, 0, math.rad(90)),
			rgb,
			mat
		)
		d.Shape = rbx.Enum.PartType.Cylinder
		return d
	end

	-- Placa com SurfaceGui; o texto vem do cliente (atributos TextKey/TextArg).
	local function sign(
		p: any,
		name: string,
		size: any,
		cframe: any,
		key: string,
		arg: string?,
		rgb
	)
		local board = part(p, name, size, cframe, rgb or PALETTE.navy)
		board.CastShadow = false
		-- Duas faces: a placa é legível pela frente e por trás.
		for _, face in { rbx.Enum.NormalId.Front, rbx.Enum.NormalId.Back } do
			local gui = rbx.Instance.new("SurfaceGui")
			gui.Name = if face == rbx.Enum.NormalId.Front then "Gui" else "GuiBack"
			gui.Face = face
			gui.SizingMode = rbx.Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 24
			gui.Parent = board
			local label = rbx.Instance.new("TextLabel")
			label.Name = "Text"
			label.Size = rbx.UDim2.fromScale(0.92, 0.84)
			label.Position = rbx.UDim2.fromScale(0.04, 0.08)
			label.BackgroundTransparency = 1
			label.TextScaled = true
			label.Font = rbx.Enum.Font.GothamBlack
			label.TextColor3 = color(PALETTE.gold)
			label.Text = ""
			label.Parent = gui
		end
		board:SetAttribute("TextKey", key)
		if arg then
			board:SetAttribute("TextArg", arg)
		end
		return board
	end

	local root = folder("City", parent)
	local G = City.GROUND_Y
	local top = G + 0.6 -- altura das calçadas

	-- ------------------------------------------------------------- áreas ocupadas
	-- Retângulos onde não pode nascer árvore nem poste.
	local busy: { { number } } = {}
	local function reserve(x: number, z: number, w: number, d: number)
		table.insert(busy, { x - w / 2, z - d / 2, x + w / 2, z + d / 2 })
	end
	for _, t in City.territories() do
		reserve(t.x, t.z, City.BLOCK_SIZE + 8, City.BLOCK_SIZE + 8)
		local ex, ez = City.entrance(t)
		local len = t.driveLength + 8
		reserve(
			ex + t.faceX * len / 2,
			ez + t.faceZ * len / 2,
			if t.faceX ~= 0 then len else 24,
			if t.faceZ ~= 0 then len else 24
		)
	end
	for _, l in City.LANDMARKS do
		reserve(l.x, l.z, l.w + 10, l.d + 10)
	end
	for _, h in City.HOUSES do
		reserve(h.x, h.z, City.HOUSE_SIZE + 6, City.HOUSE_SIZE + 6)
	end
	reserve(0, 0, City.PLAZA_SIZE + 10, City.PLAZA_SIZE + 10)
	local function isFree(x: number, z: number, margin: number): boolean
		if math.abs(x) > City.MAP_SIZE / 2 - 20 or math.abs(z) > City.MAP_SIZE / 2 - 20 then
			return false
		end
		for _, r in busy do
			if
				x > r[1] - margin
				and x < r[3] + margin
				and z > r[2] - margin
				and z < r[4] + margin
			then
				return false
			end
		end
		for _, road in City.ROADS do
			local d = City.distanceToPath(City.roadPath(road), x, z)
			if d < City.ROAD_WIDTH / 2 + 4 + margin then
				return false
			end
		end
		return true
	end

	-- ------------------------------------------------------------- chão
	local ground = folder("Ground", root)
	-- Uma peça tem no máximo 2048 studs por eixo: o chão vai em ladrilhos.
	local groundTiles = math.ceil(City.MAP_SIZE / City.MAX_PART_SIZE)
	local groundTile = City.MAP_SIZE / groundTiles
	for ix = 0, groundTiles - 1 do
		for iz = 0, groundTiles - 1 do
			part(
				ground,
				"Grass",
				v3(groundTile, 2, groundTile),
				at(
					-City.MAP_SIZE / 2 + groundTile * (ix + 0.5),
					G - 1,
					-City.MAP_SIZE / 2 + groundTile * (iz + 0.5)
				),
				PALETTE.grass,
				Mat.Grass
			)
		end
	end

	-- ------------------------------------------------------------- ruas
	local roads = folder("Roads", root)
	local roadY = G + 0.25
	local walkW = City.ROAD_WIDTH + 10
	for _, road in City.ROADS do
		local model = folder(road.id, roads)
		local path = City.roadPath(road)
		for i = 1, #path - 1 do
			local a, b = path[i], path[i + 1]
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local len = math.sqrt(dx * dx + dz * dz)
			local mid = v3((a[1] + b[1]) / 2, 0, (a[2] + b[2]) / 2)
			local look = rbx.CFrame.lookAt(mid, mid + v3(dx, 0, dz))
			part(
				model,
				"Walk",
				v3(walkW, 0.3, len + 0.2),
				look + v3(0, G + 0.15, 0),
				PALETTE.sidewalk,
				Mat.Concrete
			)
			part(
				model,
				"Asphalt",
				v3(City.ROAD_WIDTH, 0.3, len + 0.2),
				look + v3(0, roadY, 0),
				PALETTE.asphalt,
				Mat.Asphalt
			)
			if i % 2 == 0 then
				part(
					model,
					"Line",
					v3(0.8, 0.05, math.min(10, len)),
					look + v3(0, roadY + 0.18, 0),
					PALETTE.roadLine
				)
			end
			if i > 1 then
				disc(
					model,
					"JointW",
					walkW,
					0.3,
					a[1],
					G + 0.15,
					a[2],
					PALETTE.sidewalk,
					Mat.Concrete
				)
				disc(
					model,
					"JointA",
					City.ROAD_WIDTH,
					0.3,
					a[1],
					roadY,
					a[2],
					PALETTE.asphalt,
					Mat.Asphalt
				)
			end
		end
		-- Fim da rua na borda do mapa: obra (área preparada para expansão).
		if road.futureExpansion then
			local last, prev = path[#path], path[#path - 1]
			local dir = v3(last[1] - prev[1], 0, last[2] - prev[2]).Unit
			local base = v3(last[1], 0, last[2]) - dir * 6
			local look = rbx.CFrame.lookAt(base, base + dir)
			for k = -2, 2 do
				part(
					model,
					"Barrier",
					v3(6.4, 3, 1),
					look * rbx.CFrame.new(k * 7, G + 2, 0),
					if k % 2 == 0 then PALETTE.barrierA else PALETTE.barrierB
				)
			end
			model:SetAttribute("FutureExpansion", true)
		end
	end

	-- ------------------------------------------------------------- postes e árvores
	local lights = folder("StreetLights", root)
	local trees = folder("Trees", root)
	local cars = folder("ParkedCars", root)

	local function tree(p: any, x: number, z: number, y: number, scale: number)
		local key = if (math.floor(x + z) % 3) == 0 then "nature.treeAlt" else "nature.tree"
		if assets and assets(key, at(x, y, z), 14.5 * scale, p) then
			return
		end
		part(
			p,
			"Trunk",
			v3(1.6 * scale, 8 * scale, 1.6 * scale),
			at(x, y + 4 * scale, z),
			PALETTE.trunk,
			Mat.Wood
		)
		local leaves = part(
			p,
			"Leaves",
			v3(9 * scale, 9 * scale, 9 * scale),
			at(x, y + 10 * scale, z),
			if (math.floor(x + z) % 2) == 0 then PALETTE.leaves else PALETTE.leavesLight,
			Mat.Grass
		)
		leaves.Shape = rbx.Enum.PartType.Ball
		leaves.CastShadow = true
	end

	-- Arbusto e pedra: só com asset (sem versão procedural, para não poluir).
	local function bush(p: any, x: number, z: number, y: number)
		if assets then
			assets("nature.bush", at(x, y, z), 4, p, 7)
		end
	end
	local function rock(p: any, x: number, z: number, y: number)
		if assets then
			assets("nature.rock", at(x, y, z), 4, p, 8)
		end
	end

	local function lamp(x: number, z: number)
		local model = rbx.Instance.new("Model")
		model.Name = "Lamp"
		model.Parent = lights
		part(model, "Post", v3(0.8, 14, 0.8), at(x, G + 7, z), PALETTE.lampPost, Mat.Metal)
		local head =
			part(model, "Head", v3(2.4, 0.8, 2.4), at(x, G + 14.4, z), PALETTE.lampGlow, Mat.Neon)
		head.CastShadow = false
		local light = rbx.Instance.new("PointLight")
		light.Name = "Light"
		light.Range = 30
		light.Brightness = 1.4
		light.Color = color(PALETTE.lampGlow)
		light.Parent = head
	end

	for _, road in City.ROADS do
		local path = City.roadPath(road)
		local walked = 0
		for i = 1, #path - 1 do
			local a, b = path[i], path[i + 1]
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local len = math.sqrt(dx * dx + dz * dz)
			if len > 0 then
				local nx, nz = -dz / len, dx / len -- normal (lado esquerdo)
				walked += len
				local slot = math.floor(walked / 60)
				if walked % 60 < len then
					local off = City.ROAD_WIDTH / 2 + 3
					local sideSign = if slot % 2 == 0 then 1 else -1
					local x, z = a[1] + nx * off * sideSign, a[2] + nz * off * sideSign
					if slot % 2 == 0 and isFree(x, z, -6) then
						lamp(x, z)
					end
					local tx, tz =
						a[1] - nx * (off + 9) * sideSign, a[2] - nz * (off + 9) * sideSign
					if slot % 3 ~= 0 and isFree(tx, tz, 2) then
						tree(trees, tx, tz, G, 1)
					end
					-- Carros estacionados junto à calçada (só com asset).
					if assets and slot % 5 == 2 then
						local coff = City.ROAD_WIDTH / 2 - 5
						local cx, cz = a[1] - nx * coff * sideSign, a[2] - nz * coff * sideSign
						local carKey = ({
							"vehicles.carA",
							"vehicles.carB",
							"vehicles.carC",
							"vehicles.carD",
							"vehicles.carE",
						})[(slot // 5) % 5 + 1]
						local look =
							rbx.CFrame.lookAt(v3(cx, roadY, cz), v3(cx + dx, roadY, cz + dz))
						assets(carKey, look, 5.5, cars, 15)
					end
				end
			end
		end
	end
	-- Bosques nas áreas verdes livres (posições fixas, sem sorteio).
	for gx = -1200, 1200, 90 do
		for gz = -1200, 1200, 90 do
			local x, z = gx + ((gz // 90) % 3) * 22, gz + ((gx // 90) % 3) * 17
			local hash = (gx * 7 + gz * 13) % 5
			if hash == 0 and isFree(x, z, 14) then
				tree(trees, x, z, G, 1.2)
				if isFree(x + 9, z + 5, 4) then
					bush(trees, x + 9, z + 5, G)
				end
			elseif hash == 2 and isFree(x, z, 8) then
				if (gx // 90) % 4 == 0 then
					rock(trees, x, z, G)
				else
					bush(trees, x, z, G)
				end
			end
		end
	end

	-- ------------------------------------------------------------- praça
	local plaza = folder("Plaza", root)
	local P = City.PLAZA_SIZE
	part(plaza, "Sidewalk", v3(P, 1.2, P), at(0, G, 0), PALETTE.sidewalk, Mat.Concrete)
	local inner = P - 2 * City.SIDEWALK
	part(plaza, "Lawn", v3(inner, 0.2, inner), at(0, top + 0.1, 0), PALETTE.plazaGrass, Mat.Grass)
	part(plaza, "PathX", v3(inner, 0.25, 16), at(0, top + 0.15, 0), PALETTE.sidewalk, Mat.Pavement)
	part(plaza, "PathZ", v3(16, 0.25, inner), at(0, top + 0.15, 0), PALETTE.sidewalk, Mat.Pavement)
	disc(plaza, "Circle", 60, 0.3, 0, top + 0.2, 0, PALETTE.sidewalk, Mat.Pavement)
	disc(plaza, "FountainBasin", 26, 3, 0, top + 1.5, 0, PALETTE.marble, Mat.Marble)
	local water = disc(plaza, "FountainWater", 23, 0.4, 0, top + 2.9, 0, PALETTE.water, Mat.Glass)
	water.Transparency = 0.25
	disc(plaza, "FountainColumn", 3, 8, 0, top + 6, 0, PALETTE.marble, Mat.Marble)
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		tree(plaza, c[1] * 70, c[2] * 70, top, 1.1)
		tree(plaza, c[1] * 40, c[2] * 85, top, 0.9)
		lamp(c[1] * (P / 2 - 5), c[2] * (P / 2 - 5))
		local benchAt = at(c[1] * 26, top, c[2] * 14)
			* rbx.CFrame.Angles(0, if c[2] > 0 then math.pi else 0, 0)
		if not (assets and assets("props.bench", benchAt, 3.2, plaza, 10)) then
			part(
				plaza,
				"Bench",
				v3(10, 0.6, 3),
				at(c[1] * 26, top + 1.6, c[2] * 14),
				PALETTE.wood,
				Mat.Wood
			)
		end
		bush(plaza, c[1] * 58, c[2] * 58, top)
		bush(plaza, c[1] * 82, c[2] * 52, top)
	end
	sign(
		plaza,
		"LogoTotem",
		v3(22, 8, 1.5),
		at(0, top + 4.2, -40) * rbx.CFrame.Angles(0, math.rad(180), 0),
		"city.logo"
	)

	local spawn = rbx.Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Size = v3(12, 1, 12)
	spawn.CFrame = at(0, top + 0.5, 30)
	spawn.Color = color(PALETTE.sidewalk)
	spawn.Material = Mat.Concrete
	spawn.Neutral = true
	spawn.Duration = 0 -- sem campo de força
	spawn.Transparency = 0
	spawn.Parent = plaza
	count += 1

	-- ------------------------------------------------------------- casas
	local houses = folder("Houses", root)
	for n, h in City.HOUSES do
		local s = City.HOUSE_SIZE
		local model = rbx.Instance.new("Model")
		model.Name = `House{n}`
		model.Parent = houses
		local base = rbx.CFrame.lookAt(v3(h.x, 0, h.z), v3(h.x + h.faceX, 0, h.z + h.faceZ))
		local wall = PALETTE.walls[h.style] or PALETTE.walls[1]
		local roof = PALETTE.roofs[h.style] or PALETTE.roofs[1]
		local wh = 9 + h.style * 2
		part(model, "Lawn", v3(s, 0.4, s), base + v3(0, G + 0.2, 0), PALETTE.plazaGrass, Mat.Grass)
		local houseKey = ({ "buildings.houseA", "buildings.houseB", "buildings.houseC" })[(n - 1) % 3 + 1]
		if assets and assets(houseKey, base + v3(0, G + 0.4, 0), wh + 8, model, s - 2) then
			continue
		end
		part(model, "Body", v3(s - 8, wh, s - 10), base * rbx.CFrame.new(0, G + wh / 2, 1), wall)
		for _, side in { -1, 1 } do
			local r = rbx.Instance.new("WedgePart")
			r.Name = "Roof"
			r.Anchored = true
			r.Size = v3(s - 6, 6, (s - 8) / 2)
			r.CFrame = base
				* rbx.CFrame.new(0, G + wh + 3, 1 + side * (s - 8) / 4)
				* rbx.CFrame.Angles(0, if side > 0 then 0 else math.rad(180), 0)
			r.Color = color(roof)
			r.Material = Mat.SmoothPlastic
			r.Parent = model
			count += 1
		end
		part(
			model,
			"Door",
			v3(3, 6, 0.4),
			base * rbx.CFrame.new(0, G + 3, -(s - 10) / 2 + 1 - 0.2),
			PALETTE.wood,
			Mat.Wood
		)
		for _, wx in { -6, 6 } do
			part(
				model,
				"Window",
				v3(3.5, 3, 0.3),
				base * rbx.CFrame.new(wx, G + wh - 4, -(s - 10) / 2 + 0.8),
				PALETTE.glass,
				Mat.Glass
			)
		end
	end

	-- ------------------------------------------------------------- prédios públicos
	local landmarks = folder("Landmarks", root)
	for _, l in City.LANDMARKS do
		local model = rbx.Instance.new("Model")
		model.Name = l.id
		model:SetAttribute("Kind", l.kind)
		model.Parent = landmarks
		local base = rbx.CFrame.lookAt(v3(l.x, 0, l.z), v3(l.x + l.faceX, 0, l.z + l.faceZ))
		-- Em `base`, a fachada fica em -Z (frente). w = largura, d = profundidade.
		local W, D = l.w, l.d
		if l.faceX ~= 0 then
			W, D = l.d, l.w -- largura sempre ao longo da fachada
		end
		local function p(
			name: string,
			sx: number,
			sy: number,
			sz: number,
			ox: number,
			oy: number,
			oz: number,
			rgb,
			mat
		)
			return part(
				model,
				name,
				v3(sx, sy, sz),
				base * rbx.CFrame.new(ox, G + oy, oz),
				rgb,
				mat
			)
		end
		p("Lot", W, 0.6, D, 0, 0.3, 0, PALETTE.sidewalk, Mat.Concrete)
		local front = -D / 2
		if l.kind == "cityhall" then
			p("Podium", W - 16, 3, D - 20, 0, 1.5, 4, PALETTE.marble, Mat.Marble)
			p("Body", W - 30, 22, D - 40, 0, 14, 10, PALETTE.marble, Mat.Marble)
			for k = -3, 3 do
				p("Column", 2.5, 18, 2.5, k * 10, 12, front + 16, PALETTE.marble, Mat.Marble)
			end
			p("Pediment", W - 34, 4, 8, 0, 23, front + 16, PALETTE.marble, Mat.Marble)
			local dome = p("Dome", 22, 22, 22, 0, 25, 10, PALETTE.gold, Mat.SmoothPlastic)
			dome.Shape = rbx.Enum.PartType.Ball
			p("FlagPole", 0.6, 30, 0.6, -W / 2 + 10, 15, front + 6, PALETTE.lampPost, Mat.Metal)
			p("Flag", 6, 4, 0.2, -W / 2 + 13, 28, front + 6, PALETTE.gold)
			sign(
				model,
				"Sign",
				v3(30, 5, 0.6),
				base * rbx.CFrame.new(0, G + 28, front + 15.5),
				"place.cityhall"
			)
		elseif l.kind == "bank" then
			p("Body", W - 20, 20, D - 24, 0, 10, 6, { 220, 224, 232 }, Mat.Marble)
			p("Trim", W - 18, 2, D - 22, 0, 20.5, 6, PALETTE.gold)
			for k = -2, 2 do
				p("Column", 2.5, 16, 2.5, k * 9, 8, front + 10, PALETTE.marble, Mat.Marble)
			end
			p("Roof", W - 16, 2, 10, 0, 17, front + 10, { 220, 224, 232 }, Mat.Marble)
			p("Door", 8, 10, 0.4, 0, 5, front + 12.2, PALETTE.navy)
			sign(
				model,
				"Sign",
				v3(30, 5, 0.6),
				base * rbx.CFrame.new(0, G + 23, front + 11.7),
				"place.bank"
			)
		elseif l.kind == "shop" then
			p("Body", W - 20, 16, D - 24, 0, 8, 6, { 250, 246, 238 })
			p("Glass", W - 28, 10, 0.4, 0, 6, front + 12, PALETTE.glass, Mat.Glass).Transparency =
				0.3
			for k = -4, 4 do
				p(
					"Awning",
					(W - 20) / 9,
					0.6,
					8,
					k * (W - 20) / 9,
					13,
					front + 9,
					if k % 2 == 0 then PALETTE.gold else PALETTE.barrierB
				)
			end
			sign(
				model,
				"Sign",
				v3(32, 5, 0.6),
				base * rbx.CFrame.new(0, G + 19, front + 11.7),
				"place.shop"
			)
		elseif l.kind == "garage" then
			p("Body", W - 16, 20, D - 20, 0, 10, 4, { 200, 206, 214 }, Mat.Metal)
			for k = -1, 1 do
				p("Door", 22, 14, 0.4, k * 34, 7, front + 9.8, { 70, 78, 96 }, Mat.Metal)
			end
			sign(
				model,
				"Sign",
				v3(40, 5, 0.6),
				base * rbx.CFrame.new(0, G + 17.5, front + 9.6),
				"place.garage"
			)
			for k, rgb in { { 220, 60, 60 }, { 60, 120, 220 }, { 250, 250, 250 } } do
				local cx = (k - 2) * 30
				p("CarBody", 7, 2.6, 14, cx, 2.2, front + 4, rgb)
				p("CarTop", 6, 2.2, 7, cx, 4.6, front + 4.5, PALETTE.glass, Mat.Glass)
			end
		elseif l.kind == "distribution" then
			p("Warehouse", W - 20, 24, D - 30, 0, 12, 8, { 186, 196, 206 }, Mat.Metal)
			for k = -4, 4 do
				p("Rib", 1, 1, D - 28, k * (W - 24) / 8, 24.5, 8, { 150, 160, 172 }, Mat.Metal)
			end
			for k = -3, 3 do
				p("Dock", 12, 10, 0.4, k * 24, 5, front + 15, { 70, 78, 96 }, Mat.Metal)
			end
			p("TruckCab", 8, 8, 8, -40, 4, front + 6, PALETTE.gold)
			p("TruckBox", 8, 10, 20, -40, 5, front + 20 - 6, { 240, 240, 240 })
			sign(
				model,
				"Sign",
				v3(46, 6, 0.6),
				base * rbx.CFrame.new(0, G + 21, front + 14.7),
				"place.distribution"
			)
		elseif l.kind == "gas" then
			p("Canopy", W - 30, 1.5, D - 30, 0, 14, -4, { 250, 250, 250 })
			p("CanopyTrim", W - 29, 1, D - 29, 0, 13, -4, PALETTE.gold)
			for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
				p(
					"Pillar",
					1.2,
					13,
					1.2,
					c[1] * (W / 2 - 20),
					6.5,
					-4 + c[2] * (D / 2 - 20),
					PALETTE.lampPost,
					Mat.Metal
				)
			end
			for k = -1, 1, 2 do
				p("Pump", 2, 5, 1.5, k * 10, 2.5, -4, { 220, 60, 60 })
			end
			p("Store", 30, 10, 14, 0, 5, D / 2 - 9, { 250, 246, 238 })
			sign(
				model,
				"Sign",
				v3(24, 4, 0.6),
				base * rbx.CFrame.new(0, G + 16, -4 - (D - 30) / 2 - 0.4),
				"place.gas"
			)
		elseif l.kind == "park" then
			p("Lawn", W, 0.2, D, 0, 0.7, 0, PALETTE.plazaGrass, Mat.Grass)
			local pond = disc(model, "Pond", 60, 0.4, l.x, G + 0.9, l.z, PALETTE.water, Mat.Glass)
			pond.Transparency = 0.2
			for k = 0, 5 do
				local ang = k * math.pi / 3
				tree(model, l.x + math.cos(ang) * 70, l.z + math.sin(ang) * 60, G + 0.8, 1.1)
			end
			for k = -1, 1, 2 do
				p("Bench", 10, 0.6, 3, k * 40, 1.6, front + 14, PALETTE.wood, Mat.Wood)
			end
			sign(
				model,
				"Sign",
				v3(20, 4, 0.6),
				base * rbx.CFrame.new(0, G + 5, front + 2),
				"place.park"
			)
		elseif l.kind == "hospital" then
			p("Body", W - 20, 26, D - 30, 0, 13, 8, { 244, 246, 248 })
			p("Wing", 40, 16, D - 40, -W / 2 + 30, 8, 8, { 232, 236, 240 })
			p("Band", W - 19, 2, D - 29, 0, 18, 8, { 200, 40, 50 })
			p("Canopy", 36, 1, 14, 0, 9, front + 14, { 244, 246, 248 })
			p("Door", 12, 8, 0.4, 0, 4, front + 15.2, PALETTE.glass, Mat.Glass).Transparency = 0.3
			p("CrossV", 2.5, 9, 0.6, W / 2 - 22, 22, front + 14.6, { 200, 40, 50 }, Mat.Neon)
			p("CrossH", 9, 2.5, 0.6, W / 2 - 22, 22, front + 14.6, { 200, 40, 50 }, Mat.Neon)
			p("Ambulance", 7, 6, 14, W / 2 - 20, 3, front + 6, { 250, 250, 250 })
			sign(
				model,
				"Sign",
				v3(36, 5, 0.6),
				base * rbx.CFrame.new(0, G + 28, front + 14.6),
				"place.hospital"
			)
		elseif l.kind == "school" then
			p("Body", W - 20, 18, D - 36, 0, 9, 10, { 246, 214, 160 })
			p("Roof", W - 16, 1.5, D - 32, 0, 18.5, 10, { 190, 92, 72 })
			for k = -3, 3 do
				p("Window", 8, 5, 0.3, k * 18, 11, front + 18.1, PALETTE.glass, Mat.Glass)
			end
			p("Door", 10, 9, 0.4, 0, 4.5, front + 18.1, { 120, 80, 50 }, Mat.Wood)
			p("Court", 50, 0.2, 24, -W / 2 + 40, 0.7, front + 4, { 70, 140, 200 })
			p("FlagPole", 0.6, 22, 0.6, W / 2 - 12, 11, front + 6, PALETTE.lampPost, Mat.Metal)
			sign(
				model,
				"Sign",
				v3(32, 5, 0.6),
				base * rbx.CFrame.new(0, G + 22, front + 17.7),
				"place.school"
			)
		elseif l.kind == "police" then
			p("Body", W - 20, 18, D - 26, 0, 9, 6, { 220, 226, 236 })
			p("Band", W - 19, 3, D - 25, 0, 16, 6, { 30, 60, 140 })
			p("Door", 10, 9, 0.4, 0, 4.5, front + 13.2, PALETTE.glass, Mat.Glass).Transparency = 0.3
			for k = -1, 1, 2 do
				p("Car", 7, 4, 14, k * 22, 2, front + 5, { 30, 60, 140 })
				p("Siren", 3, 0.8, 1, k * 22, 4.4, front + 5, { 220, 40, 40 }, Mat.Neon)
			end
			sign(
				model,
				"Sign",
				v3(30, 5, 0.6),
				base * rbx.CFrame.new(0, G + 21, front + 12.7),
				"place.police"
			)
		elseif l.kind == "firestation" then
			p("Body", W - 20, 22, D - 26, 0, 11, 6, { 196, 60, 52 })
			for k = -1, 1 do
				p("Bay", 22, 16, 0.4, k * 30, 8, front + 13.2, { 230, 230, 230 }, Mat.Metal)
			end
			p("Tower", 14, 36, 14, W / 2 - 17, 18, 10, { 196, 60, 52 })
			p("Truck", 8, 7, 18, 0, 3.5, front + 4, { 210, 40, 40 })
			sign(
				model,
				"Sign",
				v3(34, 5, 0.6),
				base * rbx.CFrame.new(0, G + 26, front + 12.7),
				"place.firestation"
			)
		elseif l.kind == "market" then
			p("Roof", W - 16, 1.5, D - 20, 0, 16, 4, { 120, 150, 90 }, Mat.Metal)
			for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 }, { 0, -1 }, { 0, 1 } } do
				p(
					"Pillar",
					1.5,
					15,
					1.5,
					c[1] * (W / 2 - 12),
					7.5,
					4 + c[2] * (D / 2 - 14),
					PALETTE.lampPost,
					Mat.Metal
				)
			end
			local stall = { { 230, 80, 60 }, { 250, 200, 60 }, { 90, 170, 90 }, { 240, 140, 40 } }
			for k = 0, 7 do
				local sx = -W / 2 + 22 + (k % 4) * (W - 44) / 3
				local sz = if k < 4 then -12 else 18
				p("Stall", 14, 3.5, 7, sx, 1.75, sz, PALETTE.wood, Mat.Wood)
				p("Produce", 12, 1, 5, sx, 4, sz, stall[k % 4 + 1])
			end
			sign(
				model,
				"Sign",
				v3(32, 5, 0.6),
				base * rbx.CFrame.new(0, G + 19, front + 10),
				"place.market"
			)
		end
		-- Placa de endereço junto à calçada (rua + número), igual nos idiomas.
		local plate = sign(
			model,
			"AddressPlate",
			v3(14, 2.4, 0.3),
			base * rbx.CFrame.new(W / 2 - 10, G + 4, front - 0.5),
			"sign.street",
			City.landmarkAddress(l)
		)
		plate:SetAttribute("Address", true)
		p("PlatePost", 0.4, 2.8, 0.4, W / 2 - 10, 1.4, front - 0.5, PALETTE.signPost, Mat.Metal)
	end

	-- ------------------------------------------------------------- placas de rua e bairros
	-- Nome da rua a cada ~480 studs e na entrada, dos dois lados do traçado.
	local signs = folder("StreetSigns", root)
	local function streetSign(
		x: number,
		z: number,
		lookX: number,
		lookZ: number,
		key: string,
		arg: string,
		w: number
	)
		local pos = v3(x, top, z)
		part(signs, "Post", v3(0.5, 9, 0.5), at(x, top + 4.5, z), PALETTE.signPost, Mat.Metal)
		sign(
			signs,
			"StreetSign",
			v3(w, 2.2, 0.3),
			rbx.CFrame.lookAt(pos + v3(0, 9.6, 0), pos + v3(lookX, 9.6, lookZ)),
			key,
			arg,
			{ 30, 90, 60 }
		)
	end
	for _, road in City.ROADS do
		local path = City.roadPath(road)
		local walked = 0
		for i = 1, #path - 1 do
			local a, b = path[i], path[i + 1]
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local len = math.sqrt(dx * dx + dz * dz)
			if len > 0 then
				local nx, nz = -dz / len, dx / len
				if i == 1 or walked % 480 + len >= 480 then
					local off = City.ROAD_WIDTH / 2 + 6
					-- 12 studs adiante no traçado: os postes ficam no início do
					-- trecho e a placa ficava escondida atrás deles.
					local ahead = math.min(12, len / 2)
					local x = a[1] + dx / len * ahead + nx * off
					local z = a[2] + dz / len * ahead + nz * off
					if isFree(x, z, 1) then
						streetSign(x, z, -nx, -nz, "sign.street", road.name, 16)
					end
				end
				walked += len
			end
		end
	end
	-- Boas-vindas de cada bairro, na rua mais perto do centro dele.
	for _, n in City.NEIGHBORHOODS do
		local road = City.nearestRoad(n.x, n.z)
		local path = City.roadPath(road)
		local best, bi = math.huge, 1
		for i, q in path do
			local d = (q[1] - n.x) ^ 2 + (q[2] - n.z) ^ 2
			if d < best then
				best, bi = d, i
			end
		end
		-- Procura um lugar livre perto do ponto mais próximo (anda pelo traçado).
		local done = false
		for step = 0, 24 do
			local j = bi + (if step % 2 == 0 then step // 2 else -(step + 1) // 2)
			if done or j < 1 or j > #path then
				continue
			end
			local a, b = path[math.max(1, j - 1)], path[math.min(#path, j + 1)]
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local len = math.max(0.001, math.sqrt(dx * dx + dz * dz))
			local nx, nz = -dz / len, dx / len
			for _, s in { 1, -1 } do
				local off = City.ROAD_WIDTH / 2 + 7
				local x, z = path[j][1] + nx * off * s, path[j][2] + nz * off * s
				if not done and isFree(x, z, 1) then
					local pos = v3(x, top, z)
					for _, k in { -1, 1 } do
						part(
							signs,
							"DistrictPost",
							v3(0.6, 7, 0.6),
							at(x + dx / len * 6 * k, top + 3.5, z + dz / len * 6 * k),
							PALETTE.signPost,
							Mat.Metal
						)
					end
					sign(
						signs,
						"DistrictSign",
						v3(16, 5, 0.4),
						rbx.CFrame.lookAt(pos + v3(0, 9.5, 0), pos + v3(-nx * s, 9.5, -nz * s)),
						"sign.district",
						n.name
					)
					done = true
				end
			end
		end
	end

	-- ------------------------------------------------------------- territórios
	local territoriesFolder = folder("Territories", root)
	local territories: { [string]: any } = {}
	local parcelSize = Estate.PARCEL_CELLS * Estate.CELL
	local padY = top + 0.2
	for _, t in City.territories() do
		local model = rbx.Instance.new("Model")
		model.Name = t.id
		model:SetAttribute("TerritoryId", t.id)
		model:SetAttribute("Number", t.number)
		model:SetAttribute("District", t.district)
		model:SetAttribute("Address", City.address(t))
		model:SetAttribute("Neighborhood", City.neighborhoodAt(t.x, t.z).name)
		model:SetAttribute("OwnerUserId", 0)
		model:SetAttribute("OwnerName", "")
		model.Parent = territoriesFolder

		local slab = part(
			model,
			"Sidewalk",
			v3(City.BLOCK_SIZE, 1.2, City.BLOCK_SIZE),
			at(t.x, G, t.z),
			PALETTE.sidewalk,
			Mat.Concrete
		)
		model.PrimaryPart = slab

		-- Parcelas: gramado natural até serem compradas (aí viram piso).
		local parcels = folder("Parcels", model)
		local nature = folder("Nature", model)
		for px = 0, Estate.PARCELS - 1 do
			for pz = 0, Estate.PARCELS - 1 do
				local x, z = City.parcelCenter(t, px, pz, Estate)
				local tile = part(
					parcels,
					`P{px}_{pz}`,
					v3(parcelSize, 0.4, parcelSize),
					at(x, padY, z),
					PALETTE.parcelWild,
					Mat.Grass
				)
				tile:SetAttribute("Px", px)
				tile:SetAttribute("Pz", pz)
				tile:SetAttribute("Owned", false)
				if px ~= Estate.START_PX or pz ~= Estate.START_PZ then
					-- Arbustos e uma árvore pequena: somem quando a parcela é comprada.
					local group = folder(`N{px}_{pz}`, nature)
					local ox, oz = ((px * 7 + pz * 3) % 5 - 2) * 5, ((px * 3 + pz * 5) % 5 - 2) * 5
					local shrub = part(
						group,
						"Bush",
						v3(6, 4, 6),
						at(x + ox, padY + 1.5, z + oz),
						PALETTE.bush,
						Mat.Grass
					)
					shrub.Shape = rbx.Enum.PartType.Ball
					if (px + pz) % 2 == 0 then
						tree(group, x - ox, z - oz, padY, 0.8)
					end
				end
			end
		end
		folder("Items", model)

		-- Acesso: da calçada até a rua.
		local ex, ez = City.entrance(t)
		local half = City.SIDEWALK / 2
		local len = t.driveLength + half + City.ROAD_WIDTH / 2
		local cx, cz = ex + t.faceX * (len / 2 - half), ez + t.faceZ * (len / 2 - half)
		part(
			model,
			"Drive",
			v3(if t.faceX ~= 0 then len else 18, 0.3, if t.faceZ ~= 0 then len else 18),
			at(cx, G + 0.22, cz),
			PALETTE.drive,
			Mat.Asphalt
		)

		-- Placa com número, endereço e dono, ao lado da entrada.
		local sx, sz = ex + t.faceZ * 14 + t.faceX * 4, ez + t.faceX * 14 + t.faceZ * 4
		-- Dois postes nas pontas, até a base da placa: nada cobre o texto.
		local side = v3(t.faceZ, 0, -t.faceX) * 6
		for _, k in { -1, 1 } do
			part(
				model,
				"SignPost",
				v3(0.6, 4.6, 0.6),
				at(sx + side.X * k, top + 2.3, sz + side.Z * k),
				PALETTE.signPost,
				Mat.Metal
			)
		end
		local pos = v3(sx, top + 8, sz)
		local board = part(
			model,
			"SignBoard",
			v3(14, 7, 0.4),
			rbx.CFrame.lookAt(pos, pos + v3(t.faceX, 0, t.faceZ)),
			PALETTE.navy
		)
		for _, face in { rbx.Enum.NormalId.Front, rbx.Enum.NormalId.Back } do
			local gui = rbx.Instance.new("SurfaceGui")
			gui.Name = if face == rbx.Enum.NormalId.Front then "Gui" else "GuiBack"
			gui.Face = face
			gui.SizingMode = rbx.Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 30
			gui.Parent = board
			for _, row in
				{
					{ "Title", 0.05, 0.36, rbx.Enum.Font.GothamBlack, PALETTE.gold },
					{ "Subtitle", 0.43, 0.26, rbx.Enum.Font.GothamMedium, { 255, 255, 255 } },
					{ "Footer", 0.72, 0.22, rbx.Enum.Font.Gotham, { 190, 200, 220 } },
				}
			do
				local label = rbx.Instance.new("TextLabel")
				label.Name = row[1]
				label.Position = rbx.UDim2.fromScale(0.05, row[2])
				label.Size = rbx.UDim2.fromScale(0.9, row[3])
				label.BackgroundTransparency = 1
				label.TextScaled = true
				label.Font = row[4]
				label.TextColor3 = color(row[5])
				label.Text = ""
				label.Parent = gui
			end
		end

		territories[t.id] = model
	end

	return {
		root = root,
		territories = territories,
		spawn = spawn,
		partCount = count,
	}
end

return CityBuilder
