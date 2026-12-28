--!strict
--[[
	City: planta da Empire City, em dados puros.

	A cidade não é uma grade: é uma lista de avenidas (curvas, por pontos de
	controle), territórios dos jogadores, prédios públicos, bairros
	decorativos, parques, colinas e montanhas. O CityBuilder (servidor) desenha
	tudo a partir daqui, e um teste automático confere que nada se sobrepõe
	(território x rua x prédio). Para crescer a cidade, acrescente dados.

	Coordenadas em studs no plano X/Z; a praça fica em (0, 0).
	Módulo PURO (testado com Lune).
]]

local City = {}

City.NAME = "Empire City"
City.GROUND_Y = 0
City.MAP_SIZE = 4200 -- lado do chão da cidade
City.MAX_PART_SIZE = 2048 -- limite do Roblox por eixo de uma peça
City.ROAD_WIDTH = 36
City.SIDEWALK = 8 -- calçada em volta de cada território
-- Lado da área construível de um território: igual a Estate.sizeStuds() (teste confere).
City.TERRITORY = 400
City.BLOCK_SIZE = City.TERRITORY + 2 * City.SIDEWALK
City.PLAZA_SIZE = 300
City.ROAD_SAMPLE = 20 -- distância entre pontos ao desenhar curvas

export type District = "Centro" | "Comercial" | "Residencial" | "Industrial"
export type Point = { number }

export type Road = {
	id: string,
	name: string, -- nome próprio (igual nos dois idiomas)
	points: { Point }, -- pontos de controle (curva suave passando por eles)
	-- Termina na borda do mapa com obra: preparado para expansão.
	futureExpansion: boolean?,
}

export type TerritorySpec = { id: string, number: number, x: number, z: number, district: District }

export type Territory = {
	id: string,
	number: number,
	district: District,
	x: number, -- centro
	z: number,
	-- Lado de entrada (vetor unitário em X ou Z) e acesso até a rua.
	faceX: number,
	faceZ: number,
	driveLength: number,
	roadId: string,
	address: number,
}

export type Landmark = {
	id: string,
	-- cityhall | bank | shop | garage | distribution | gas | park | hospital
	-- | school | police | firestation | market
	kind: string,
	x: number,
	z: number,
	w: number,
	d: number,
	faceX: number, -- fachada voltada para (faceX, faceZ)
	faceZ: number,
}

export type House = { x: number, z: number, faceX: number, faceZ: number, style: number }
export type Mound = { x: number, z: number, size: number, height: number }

City.ROADS = {
	{
		id = "central_n",
		name = "Avenida Central",
		points = { { 0, -150 }, { 0, -1000 }, { 0, -1960 } },
		futureExpansion = true,
	},
	{
		id = "central_s",
		name = "Avenida Central",
		points = { { 0, 150 }, { 0, 1000 }, { 0, 1960 } },
		futureExpansion = true,
	},
	{
		id = "palmeiras",
		name = "Avenida das Palmeiras",
		points = { { 150, 0 }, { 420, -50 }, { 700, -200 }, { 1200, -220 }, { 1960, -220 } },
		futureExpansion = true,
	},
	{
		id = "parque",
		name = "Avenida do Parque",
		points = { { -150, 0 }, { -430, 100 }, { -720, 300 }, { -1250, 400 }, { -1960, 420 } },
		futureExpansion = true,
	},
	{
		id = "montanhas",
		name = "Rua das Montanhas",
		points = { { 0, -780 }, { -370, -780 }, { -740, -800 }, { -1330, -780 }, { -1960, -750 } },
		futureExpansion = true,
	},
	{
		id = "porto",
		name = "Rua do Porto",
		points = { { 0, 870 }, { 420, 900 }, { 1000, 1000 }, { 1660, 1030 }, { 1960, 1030 } },
		futureExpansion = true,
	},
} :: { Road }

-- 10 territórios (um por jogador do servidor), como no esboço do dono.
City.TERRITORY_SPECS = {
	{ id = "T1", number = 1, x = -1275, z = -340, district = "Residencial" },
	{ id = "T2", number = 2, x = -560, z = -1390, district = "Comercial" },
	{ id = "T3", number = 3, x = 560, z = -1390, district = "Comercial" },
	{ id = "T4", number = 4, x = 1275, z = -715, district = "Centro" },
	{ id = "T5", number = 5, x = -1360, z = 860, district = "Residencial" },
	{ id = "T6", number = 6, x = -560, z = 1445, district = "Residencial" },
	{ id = "T7", number = 7, x = 850, z = 1530, district = "Industrial" },
	{ id = "T8", number = 8, x = 1360, z = 510, district = "Industrial" },
	{ id = "T9", number = 9, x = 560, z = 470, district = "Centro" },
	{ id = "T10", number = 10, x = -560, z = -340, district = "Centro" },
} :: { TerritorySpec }

City.LANDMARKS = {
	{
		id = "cityhall",
		kind = "cityhall",
		x = 510,
		z = -560,
		w = 160,
		d = 120,
		faceX = -1,
		faceZ = 0,
	},
	{ id = "garage", kind = "garage", x = 1700, z = -560, w = 180, d = 130, faceX = 0, faceZ = 1 },
	{ id = "bank", kind = "bank", x = -280, z = 650, w = 140, d = 110, faceX = 1, faceZ = 0 },
	{ id = "shop", kind = "shop", x = -280, z = 400, w = 140, d = 110, faceX = 1, faceZ = 0 },
	{ id = "gas", kind = "gas", x = 420, z = 1110, w = 130, d = 100, faceX = 0, faceZ = -1 },
	{
		id = "distribution",
		kind = "distribution",
		x = 1360,
		z = 1500,
		w = 260,
		d = 180,
		faceX = 0,
		faceZ = -1,
	},
	{ id = "park", kind = "park", x = -1190, z = -1290, w = 280, d = 230, faceX = 0, faceZ = 1 },
	-- Pontos de interesse da fila 24 (serviços públicos e mercado).
	{
		id = "hospital",
		kind = "hospital",
		x = -1260,
		z = 290,
		w = 170,
		d = 130,
		faceX = 0,
		faceZ = 1,
	},
	{
		id = "school",
		kind = "school",
		x = -1100,
		z = -690,
		w = 160,
		d = 120,
		faceX = 0,
		faceZ = -1,
	},
	{ id = "police", kind = "police", x = -760, z = 200, w = 120, d = 100, faceX = 0, faceZ = 1 },
	{
		id = "firestation",
		kind = "firestation",
		x = -600,
		z = -890,
		w = 130,
		d = 100,
		faceX = 0,
		faceZ = 1,
	},
	{ id = "market", kind = "market", x = -110, z = -390, w = 150, d = 110, faceX = 1, faceZ = 0 },
} :: { Landmark }

-- Bairros com nome (fila 24). Nome próprio, igual nos dois idiomas. O bairro
-- de um ponto é o de menor distância relativa ao raio (City.districtAt).
export type Neighborhood = { id: string, name: string, x: number, z: number, r: number }
City.NEIGHBORHOODS = {
	{ id = "centro", name = "Centro", x = 0, z = 0, r = 700 },
	{ id = "vila_oeste", name = "Vila Oeste", x = -1650, z = -250, r = 500 },
	{ id = "jardim_sul", name = "Jardim Sul", x = 260, z = 1450, r = 450 },
	{ id = "vale_verde", name = "Vale Verde", x = -950, z = 1450, r = 450 },
	{ id = "industrial", name = "Distrito Industrial", x = 1250, z = 1150, r = 650 },
	{ id = "alto_comercial", name = "Alto Comercial", x = 0, z = -1350, r = 700 },
	{ id = "bosque", name = "Bosque do Parque", x = -1200, z = -1100, r = 500 },
	{ id = "palmeiras", name = "Jardim das Palmeiras", x = 1350, z = -600, r = 550 },
} :: { Neighborhood }

-- Montanhas na borda e colinas (relevo feito com o Terrain).
City.MOUNTAINS = {
	{ x = -1700, z = -1800, size = 700, height = 420 },
	{ x = -950, z = -1950, size = 500, height = 300 },
	{ x = 1200, z = -1880, size = 640, height = 400 },
	{ x = 1870, z = -1400, size = 500, height = 330 },
	{ x = -1900, z = 1900, size = 580, height = 360 },
	{ x = 1900, z = 1900, size = 600, height = 400 },
	{ x = 2000, z = 560, size = 400, height = 260 },
} :: { Mound }

City.HILLS = {
	{ x = -1500, z = 1450, size = 220, height = 45 },
	{ x = 1090, z = -1190, size = 250, height = 55 },
	{ x = -1870, z = -1190, size = 270, height = 65 },
	{ x = 1790, z = 85, size = 200, height = 45 },
} :: { Mound }

-- Bairros residenciais decorativos: fileiras de casas.
local function row(
	list: { House },
	x0: number,
	z0: number,
	dx: number,
	dz: number,
	n: number,
	fx: number,
	fz: number
)
	for k = 0, n - 1 do
		table.insert(
			list,
			{ x = x0 + k * dx, z = z0 + k * dz, faceX = fx, faceZ = fz, style = (k % 3) + 1 }
		)
	end
end

local HOUSES: { House } = {}
row(HOUSES, -1840, -480, 0, 60, 8, 1, 0) -- Vila Oeste
row(HOUSES, 200, 1260, 0, 70, 7, -1, 0) -- Jardim Sul (lado da avenida)
row(HOUSES, 320, 1260, 0, 70, 7, 1, 0)
row(HOUSES, -950, 1300, 0, 70, 6, 1, 0) -- Vale Verde
City.HOUSES = HOUSES
City.HOUSE_SIZE = 30

-- ------------------------------------------------------------ geometria

-- Curva suave (Catmull-Rom) passando pelos pontos de controle.
function City.sample(points: { Point }, spacing: number?): { Point }
	local step = spacing or City.ROAD_SAMPLE
	local out: { Point } = {}
	local n = #points
	for i = 1, n - 1 do
		local p0 = points[math.max(i - 1, 1)]
		local p1 = points[i]
		local p2 = points[i + 1]
		local p3 = points[math.min(i + 2, n)]
		local len = math.sqrt((p2[1] - p1[1]) ^ 2 + (p2[2] - p1[2]) ^ 2)
		local steps = math.max(1, math.ceil(len / step))
		for s = 0, steps - 1 do
			local t = s / steps
			local t2, t3 = t * t, t * t * t
			local function axis(k: number): number
				return 0.5
					* (
						2 * p1[k]
						+ (-p0[k] + p2[k]) * t
						+ (2 * p0[k] - 5 * p1[k] + 4 * p2[k] - p3[k]) * t2
						+ (-p0[k] + 3 * p1[k] - 3 * p2[k] + p3[k]) * t3
					)
			end
			table.insert(out, { axis(1), axis(2) })
		end
	end
	table.insert(out, { points[n][1], points[n][2] })
	return out
end

local sampledCache: { [string]: { Point } } = {}
function City.roadPath(road: Road): { Point }
	local cached = sampledCache[road.id]
	if not cached then
		cached = City.sample(road.points)
		sampledCache[road.id] = cached
	end
	return cached
end

-- Distância de um ponto até uma polilinha, e a distância percorrida até o
-- ponto mais próximo (para numerar endereços).
function City.distanceToPath(path: { Point }, x: number, z: number): (number, number, number)
	local best, bestAlong, walked, side = math.huge, 0, 0, 1
	for i = 1, #path - 1 do
		local a, b = path[i], path[i + 1]
		local vx, vz = b[1] - a[1], b[2] - a[2]
		local len2 = vx * vx + vz * vz
		local t = if len2 > 0
			then math.clamp(((x - a[1]) * vx + (z - a[2]) * vz) / len2, 0, 1)
			else 0
		local px, pz = a[1] + vx * t, a[2] + vz * t
		local dist = math.sqrt((x - px) ^ 2 + (z - pz) ^ 2)
		local seg = math.sqrt(len2)
		if dist < best then
			best, bestAlong = dist, walked + seg * t
			-- Lado da rua (no sentido do traçado): esquerda = 1, direita = 0.
			side = if vx * (z - a[2]) - vz * (x - a[1]) < 0 then 1 else 0
		end
		walked += seg
	end
	return best, bestAlong, side
end

function City.nearestRoad(x: number, z: number): (Road, number, number)
	local bestRoad, bestDist, bestAlong = City.ROADS[1], math.huge, 0
	for _, road in City.ROADS do
		local d, along = City.distanceToPath(City.roadPath(road), x, z)
		if d < bestDist then
			bestRoad, bestDist, bestAlong = road, d, along
		end
	end
	return bestRoad, bestDist, bestAlong
end

local SIDES = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

-- Escolhe o lado do território mais perto de uma rua (andando em linha reta
-- a partir do meio da calçada) e calcula o acesso e o endereço.
local function resolve(spec: TerritorySpec): Territory
	local half = City.BLOCK_SIZE / 2
	local best: Territory? = nil
	for _, side in SIDES do
		local sx, sz = spec.x + side[1] * half, spec.z + side[2] * half
		for len = 0, 800, 4 do
			local x, z = sx + side[1] * len, sz + side[2] * len
			local road, dist, along = City.nearestRoad(x, z)
			if dist <= City.ROAD_WIDTH / 2 then
				if best == nil or len < best.driveLength then
					-- Ímpares de um lado da rua, pares do outro (como numa cidade real).
					local _, _, roadSide = City.distanceToPath(City.roadPath(road), spec.x, spec.z)
					best = {
						id = spec.id,
						number = spec.number,
						district = spec.district,
						x = spec.x,
						z = spec.z,
						faceX = side[1],
						faceZ = side[2],
						driveLength = len,
						roadId = road.id,
						address = math.max(10, math.floor(along / 10) * 10) + roadSide,
					}
				end
				break
			end
		end
	end
	assert(best, `território {spec.id} sem acesso a nenhuma rua`)
	return best
end

local territoriesCache: { Territory }? = nil
function City.territories(): { Territory }
	if territoriesCache then
		return territoriesCache
	end
	local list = {}
	for _, spec in City.TERRITORY_SPECS do
		table.insert(list, resolve(spec))
	end
	territoriesCache = list
	return list
end

function City.territoryById(id: string): Territory?
	for _, t in City.territories() do
		if t.id == id then
			return t
		end
	end
	return nil
end

function City.roadById(id: string): Road?
	for _, road in City.ROADS do
		if road.id == id then
			return road
		end
	end
	return nil
end

function City.neighborhoodAt(x: number, z: number): Neighborhood
	local best, bestK = City.NEIGHBORHOODS[1], math.huge
	for _, n in City.NEIGHBORHOODS do
		local k = math.sqrt((x - n.x) ^ 2 + (z - n.z) ^ 2) / n.r
		if k < bestK then
			best, bestK = n, k
		end
	end
	return best
end

-- Endereço de um prédio público: rua mais perto da fachada + número pelo
-- trecho percorrido (pares/ímpares por lado, como nos territórios).
function City.landmarkAddress(l: Landmark): string
	local fx, fz = l.x + l.faceX * (l.w / 2 + 10), l.z + l.faceZ * (l.d / 2 + 10)
	local road = City.nearestRoad(fx, fz)
	local _, along, side = City.distanceToPath(City.roadPath(road), l.x, l.z)
	return `{road.name}, {math.max(10, math.floor(along / 10) * 10) + side}`
end

-- "Avenida das Palmeiras, 400"
function City.address(t: Territory): string
	local road = City.roadById(t.roadId)
	return `{road and road.name or "?"}, {t.address}`
end

-- Moldura do território: coordenadas LOCAIS (lx, lz) em studs a partir do
-- canto da frente-esquerda. lz = 0 encosta na rua (lado de entrada); lz cresce
-- para os fundos. Mesmo terreno, mesma planta, seja qual for o lado da rua:
-- a construção salva funciona em qualquer território.
-- Local -Z aponta para a rua (como CFrame.lookAt(centro, centro + face)).
function City.localToWorld(t: Territory, lx: number, lz: number): (number, number)
	local half = City.TERRITORY / 2
	local ux, uz = lx - half, lz - half
	-- direita = (-faceZ, faceX); fundos = (-faceX, -faceZ)
	return t.x - t.faceZ * ux - t.faceX * uz, t.z + t.faceX * ux - t.faceZ * uz
end

function City.worldToLocal(t: Territory, wx: number, wz: number): (number, number)
	local half = City.TERRITORY / 2
	local dx, dz = wx - t.x, wz - t.z
	return -t.faceZ * dx + t.faceX * dz + half, -t.faceX * dx - t.faceZ * dz + half
end

-- Giro (em radianos, no eixo Y) que leva o -Z local para a frente do território.
function City.yaw(t: Territory): number
	return math.atan2(-t.faceX, -t.faceZ)
end

-- `estate` é o Shared.Config.Estate (passado para manter este módulo puro).
function City.parcelCenter(t: Territory, px: number, pz: number, estate: any): (number, number)
	local size = estate.PARCEL_CELLS * estate.CELL
	return City.localToWorld(t, (px + 0.5) * size, (pz + 0.5) * size)
end

-- Ponto de chegada: na calçada, no meio do lado de entrada.
function City.entrance(t: Territory): (number, number)
	local d = City.TERRITORY / 2 + City.SIDEWALK / 2
	return t.x + t.faceX * d, t.z + t.faceZ * d
end

-- Pontos separados na calçada para os funcionários de cada função.
function City.staffSpawn(t: Territory, roleIndex: number, index: number): (number, number)
	local x, z = City.entrance(t)
	local offset = (roleIndex - 2) * 19 + (index - 1) * 4
	return x - t.faceZ * offset, z + t.faceX * offset
end

return City
