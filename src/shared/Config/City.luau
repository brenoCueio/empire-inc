--!strict
--[[
	City: layout da cidade da V0.1, em dados puros.

	A cidade é uma grade de 3 x 3 quarteirões separados por avenidas. O
	quarteirão do meio é a Praça (spawn); os outros 8 têm 4 terrenos P cada
	(32 terrenos para até 8 jogadores com folga).

	Tudo é medido em studs. O CityBuilder (servidor) desenha a cidade a partir
	daqui, então mudar o mapa = mudar estes números, sem tocar em código.
	Módulo PURO (testado com Lune).
]]

local City = {}

City.BLOCK_SIZE = 120 -- lado de um quarteirão (calçada incluída)
City.ROAD_WIDTH = 32 -- largura da avenida entre quarteirões
City.SIDEWALK = 6 -- largura da calçada na borda do quarteirão
City.LOT_SIZE = 48 -- terreno P: 12 x 12 células de 4 studs
City.CELL = 4
City.GROUND_Y = 0 -- altura do chão

City.PITCH = City.BLOCK_SIZE + City.ROAD_WIDTH -- distância entre centros de quarteirões
City.GRID = 1 -- quarteirões de -GRID a +GRID em X e Z
City.EXTENT = (2 * City.GRID + 1) * City.PITCH + City.ROAD_WIDTH -- lado total do mapa

export type District = "Centro" | "Comercial" | "Residencial" | "Industrial"

export type Block = {
	id: string,
	i: number, -- índice em X (-1, 0, 1)
	j: number, -- índice em Z (-1, 0, 1)
	district: District?,
	plaza: boolean,
}

export type Slot = {
	id: string,
	blockId: string,
	district: District,
	size: "P",
	x: number, -- centro do terreno
	z: number,
	frontX: number, -- -1 ou 1: lado (em X) onde fica a frente do terreno, virada para a avenida
}

-- Bairros por quarteirão; o centro é a praça.
local DISTRICTS: { [string]: District } = {
	["0,-1"] = "Centro",
	["0,1"] = "Centro",
	["1,-1"] = "Comercial",
	["1,0"] = "Comercial",
	["1,1"] = "Comercial",
	["-1,-1"] = "Residencial",
	["-1,0"] = "Residencial",
	["-1,1"] = "Industrial",
}

local BLOCK_LETTERS = { "A", "B", "C", "D", "E", "F", "G", "H", "I" }

function City.blocks(): { Block }
	local list: { Block } = {}
	local n = 0
	for j = -City.GRID, City.GRID do
		for i = -City.GRID, City.GRID do
			n += 1
			local key = `{i},{j}`
			table.insert(list, {
				id = BLOCK_LETTERS[n],
				i = i,
				j = j,
				district = DISTRICTS[key],
				plaza = i == 0 and j == 0,
			})
		end
	end
	return list
end

function City.blockCenter(block: Block): (number, number)
	return block.i * City.PITCH, block.j * City.PITCH
end

-- 4 terrenos por quarteirão (2 x 2). A frente de cada terreno aponta para a
-- avenida mais próxima no eixo X, para a placa ficar virada para a rua.
function City.slots(): { Slot }
	local list: { Slot } = {}
	local inner = City.BLOCK_SIZE - 2 * City.SIDEWALK -- área útil do quarteirão
	local gap = inner - 2 * City.LOT_SIZE -- espaço entre os dois terrenos
	local offset = City.LOT_SIZE / 2 + gap / 2
	for _, block in City.blocks() do
		if block.plaza then
			continue
		end
		local cx, cz = City.blockCenter(block)
		local n = 0
		for _, dz in { -1, 1 } do
			for _, dx in { -1, 1 } do
				n += 1
				table.insert(list, {
					id = `{block.id}{n}`,
					blockId = block.id,
					district = block.district :: District,
					size = "P",
					x = cx + dx * offset,
					z = cz + dz * offset,
					frontX = dx,
				})
			end
		end
	end
	return list
end

function City.slotById(id: string): Slot?
	for _, slot in City.slots() do
		if slot.id == id then
			return slot
		end
	end
	return nil
end

-- Coordenadas das avenidas (linhas centrais), em X e em Z.
function City.roadLines(): { number }
	local lines = {}
	for k = -City.GRID, City.GRID + 1 do
		table.insert(lines, (k - 0.5) * City.PITCH)
	end
	return lines
end

return City
