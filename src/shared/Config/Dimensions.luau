--!strict
--[[
	Dimensions: padrão dimensional do Empire Tycoon Inc. (em studs).

	Régua: o personagem R15 padrão do Roblox, ~5,5 studs de altura e
	~2,3 studs de ombro a ombro. Proporções reais divididas por ~0,32 m/stud
	e arredondadas para o que fica bom na câmera de terceira pessoa.
	Todo item novo, modelo importado e prédio da cidade segue esta tabela
	(docs/DIMENSIONS.md explica cada valor). Módulo PURO, sem requires.
]]

return table.freeze({
	CHARACTER_HEIGHT = 5.5,
	CHARACTER_WIDTH = 2.3,

	-- Grade e andares
	CELL = 4, -- 1 célula = 4 × 4 studs
	FLOOR_HEIGHT = 12, -- de piso a piso (pé-direito livre ~11,8)
	FLOOR_THICKNESS = 0.2,

	-- Paredes, portas e janelas
	WALL_HEIGHT = 12, -- encosta no piso do andar de cima
	WALL_THICKNESS = 0.8,
	HALF_WALL_HEIGHT = 3.5,
	DOOR_WIDTH = 3, -- vão livre por célula (porta dupla = 2 células, 7 studs)
	DOOR_HEIGHT = 7.5,
	WINDOW_SILL = 3,
	WINDOW_TOP = 9,

	-- Escadas: 2 células de largura × 4 de comprimento, 16 degraus de 0,75 (≈37°)
	STEP_RISE = 0.75,
	STAIRS_WIDTH_CELLS = 2,
	STAIRS_LENGTH_CELLS = 4,
	RAIL_HEIGHT = 3,

	-- Móveis e equipamentos
	COUNTER_HEIGHT = 3.2,
	TABLE_HEIGHT = 2.8,
	SEAT_HEIGHT = 1.7,
	SHELF_HEIGHT = 5.6,
	FRIDGE_HEIGHT = 6.5,
	RACK_HEIGHT = 9,

	-- Logística e trânsito
	ROAD_LANE = 14,
	PARKING_W_CELLS = 3, -- vaga 12 × 20 studs
	PARKING_D_CELLS = 5,
	DOCK_HEIGHT = 4, -- altura da carroceria
	DOCK_W_CELLS = 3,
	DOCK_D_CELLS = 2,
	VEHICLE_PICKUP = { w = 6.5, l = 14, h = 6 },
	VEHICLE_VAN = { w = 7, l = 16, h = 8 },
	VEHICLE_TRUCK = { w = 9, l = 30, h = 12 },
})
