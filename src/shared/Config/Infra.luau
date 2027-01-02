--!strict
--[[
	Infra: ruas e infraestrutura (diretriz de 2026-12-29, "Infraestrutura
	realista"). Diz o que cada piso permite e o que cada vaga exige. Tudo aqui
	é ajustável sem mexer em código. Módulo PURO, sem requires.

	Piso fora de SURFACES é piso de pedestre: carro não passa por mármore,
	madeira ou azulejo só porque há espaço livre.
]]

export type Surface = {
	kind: string, -- tipo de superfície (asphalt, concrete, paver...)
	vehicles: boolean, -- carros podem circular
	pedestrians: boolean,
	parking: boolean, -- aceita vaga em cima
	trucks: boolean, -- aguenta caminhão
	equipment: boolean, -- aceita móveis e equipamentos em cima
	maxSpeed: number, -- studs por segundo
	sound: string, -- chave do som de circulação
}

local Infra = {}

local function surface(kind: string, maxSpeed: number, trucks: boolean, sound: string): Surface
	return table.freeze({
		kind = kind,
		vehicles = true,
		pedestrians = true,
		parking = true,
		trucks = trucks,
		equipment = true,
		maxSpeed = maxSpeed,
		sound = sound,
	})
end

Infra.PEDESTRIAN = table.freeze({
	kind = "pedestrian",
	vehicles = false,
	pedestrians = true,
	parking = false,
	trucks = false,
	equipment = true,
	maxSpeed = 0,
	sound = "",
}) :: Surface

-- Famílias de pavimento. O id no catálogo é "<família>_<tamanho>".
Infra.PAVING = {
	road = surface("asphalt", 16, true, "tires_asphalt"),
	asphalt_dark = surface("asphalt", 16, true, "tires_asphalt"),
	asphalt_light = surface("asphalt", 16, true, "tires_asphalt"),
	asphalt_new = surface("asphalt", 18, true, "tires_asphalt"),
	asphalt_worn = surface("asphalt", 13, true, "tires_rough"),
	asphalt_cracked = surface("asphalt", 12, true, "tires_rough"),
	concrete_road = surface("concrete", 16, true, "tires_concrete"),
	garage_floor = surface("garage", 10, false, "tires_concrete"),
	industrial_floor = surface("industrial", 12, true, "tires_concrete"),
	paver_road = surface("paver", 11, true, "tires_paver"),
} :: { [string]: Surface }
-- Tamanhos: 1 e 3 e 6 células de lado; "lot" = 6 × 5, chão de duas vagas.
Infra.PAVING_SIZES = { "1", "3", "6", "lot" }

Infra.SURFACES = {} :: { [string]: Surface }
for family, s in Infra.PAVING do
	for _, size in Infra.PAVING_SIZES do
		Infra.SURFACES[`{family}_{size}`] = s
	end
end

function Infra.surface(itemId: string): Surface
	return Infra.SURFACES[itemId] or Infra.PEDESTRIAN
end

-- Vagas de clientes. A pegada (3 × 5) vem do catálogo; a entrada é o lado -Z.
Infra.SPOTS = {
	parking_spot = { vehicle = "car" },
} :: { [string]: { vehicle: string } }

-- Baias de abastecimento: param um carro como a vaga, mas não são vagas (não
-- entram na curva de preço nem na contagem; ver Config/Fuel).
Infra.BAYS = {
	fuel_bay = { vehicle = "car" },
	wash_bay = { vehicle = "car" },
} :: { [string]: { vehicle: string } }

-- Qualquer lugar onde um carro de cliente para.
function Infra.stop(itemId: string): { vehicle: string }?
	return Infra.SPOTS[itemId] or Infra.BAYS[itemId]
end

-- Faixa livre de asfalto na entrada da vaga, em células, na largura da vaga.
Infra.MANEUVER_CELLS = 3
-- Um carro ocupa um quadrado de 3 × 3 células para andar e virar.
Infra.LANE_CELLS = 3
-- Andar mais fundo que as regras de carro e de acesso olham (subsolo).
Infra.LOWEST_LEVEL = -2

-- Altura entre andares (igual a Estate.FLOOR_HEIGHT; o teste confere).
Infra.FLOOR_HEIGHT = 12

-- Veículos em studs: comprimento, largura, entre-eixos e ângulo máximo das
-- rodas (graus). Servem para conferir se a manobra cabe.
Infra.VEHICLES = {
	car = { l = 12, w = 5.5, wheelbase = 7.2, steer = 42 },
	van = { l = 16, w = 7, wheelbase = 9.6, steer = 42 },
	truck = { l = 30, w = 9, wheelbase = 18, steer = 45 },
}

-- Barra de altura nas bocas das rampas de carro (studs acima da pista): picape e
-- van passam, caminhão não. O bloqueio é físico, por grupo de colisão: a peça
-- invisível da barra só encosta em veículo do grupo TRUCK_GROUP.
Infra.HEIGHT_BAR = 9
Infra.BAR_GROUP = "EmpireHeightBar"
Infra.TRUCK_GROUP = "EmpireTruck"

-- Acesso autorizado à rua pública: rampa do meio-fio no centro da frente.
-- Células contadas a partir do meio do terreno.
Infra.STREET_FROM, Infra.STREET_TO = -3, 2

-- Peças de parede por onde um carro passa e objetos que ele pode atropelar
-- (pinturas no chão, lombadas).
Infra.VEHICLE_OPENINGS = { parking_gate = true } :: { [string]: boolean }
Infra.DRIVE_OVER = {
	crosswalk = true,
	road_arrow = true,
	road_arrow_turn = true,
	speed_bump = true,
} :: { [string]: boolean }

return Infra
