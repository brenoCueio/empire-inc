--!strict
--[[
	Catalog: catálogo único de itens que o jogador compra e coloca no terreno.

	Um item novo = uma entrada nesta tabela + o nome em Strings ("item.<id>").
	Nenhum serviço precisa mudar. Preços ficam aqui para serem ajustados sem
	mexer em código (ver GDD, "Economia central").

	Medidas:
	- w, d: tamanho em células da grade (1 célula = City.CELL studs) com r = 0.
	- h: altura em studs (só visual).
	- layer: "floor" (pisos) ou "object" (todo o resto). Um piso e um objeto
	  podem ocupar a mesma célula; dois do mesmo layer não.
	- shape: como o ItemModel desenha o item (formas simples, visual próprio).
	- color: RGB 0-255. material: nome de Enum.Material.
	Módulo PURO (testado com Lune).
]]

export type Category = "structure" | "furniture" | "decor"
export type Layer = "floor" | "object"

export type Item = {
	id: string,
	category: Category,
	layer: Layer,
	shape: string,
	w: number,
	d: number,
	h: number,
	price: number,
	color: { number },
	material: string,
	-- "stairs" ou "elevator": regras especiais em BuildLogic.
	special: string?,
}

local Catalog = {}

Catalog.CATEGORIES = { "structure", "furniture", "decor" } :: { Category }

local ITEMS: { Item } = {
	-- Estrutura
	{
		id = "floor_concrete",
		category = "structure",
		layer = "floor",
		shape = "floor",
		w = 1,
		d = 1,
		h = 0.2,
		price = 15,
		color = { 196, 196, 190 },
		material = "SmoothPlastic",
	},
	{
		id = "floor_wood",
		category = "structure",
		layer = "floor",
		shape = "floor",
		w = 1,
		d = 1,
		h = 0.2,
		price = 30,
		color = { 168, 118, 72 },
		material = "WoodPlanks",
	},
	{
		id = "floor_tile",
		category = "structure",
		layer = "floor",
		shape = "floor",
		w = 1,
		d = 1,
		h = 0.2,
		price = 40,
		color = { 232, 236, 240 },
		material = "Marble",
	},
	{
		id = "floor_slab",
		category = "structure",
		layer = "floor",
		shape = "floor",
		w = 4,
		d = 4,
		h = 0.2,
		price = 220,
		color = { 196, 196, 190 },
		material = "Concrete",
	},
	{
		id = "floor_wood_big",
		category = "structure",
		layer = "floor",
		shape = "floor",
		w = 4,
		d = 4,
		h = 0.2,
		price = 440,
		color = { 168, 118, 72 },
		material = "WoodPlanks",
	},
	{
		id = "wall",
		category = "structure",
		layer = "object",
		shape = "wall",
		w = 1,
		d = 1,
		h = 12,
		price = 60,
		color = { 238, 232, 220 },
		material = "SmoothPlastic",
	},
	{
		id = "wall_window",
		category = "structure",
		layer = "object",
		shape = "wallWindow",
		w = 1,
		d = 1,
		h = 12,
		price = 110,
		color = { 238, 232, 220 },
		material = "SmoothPlastic",
	},
	{
		id = "wall_door",
		category = "structure",
		layer = "object",
		shape = "wallDoor",
		w = 1,
		d = 1,
		h = 12,
		price = 140,
		color = { 238, 232, 220 },
		material = "SmoothPlastic",
	},
	{
		id = "half_wall",
		category = "structure",
		layer = "object",
		shape = "halfWall",
		w = 1,
		d = 1,
		h = 4,
		price = 35,
		color = { 52, 62, 92 },
		material = "SmoothPlastic",
	},
	{
		id = "stairs",
		category = "structure",
		layer = "object",
		shape = "stairs",
		special = "stairs",
		w = 1,
		d = 3,
		h = 12,
		price = 400,
		color = { 150, 156, 168 },
		material = "Concrete",
	},
	{
		id = "elevator",
		category = "structure",
		layer = "object",
		shape = "elevator",
		special = "elevator",
		w = 2,
		d = 2,
		h = 12,
		price = 2_500,
		color = { 60, 70, 100 },
		material = "Metal",
	},
	-- Móveis (base da futura loja)
	{
		id = "counter",
		category = "furniture",
		layer = "object",
		shape = "counter",
		w = 2,
		d = 1,
		h = 3.5,
		price = 350,
		color = { 40, 52, 84 },
		material = "SmoothPlastic",
	},
	{
		id = "shelf",
		category = "furniture",
		layer = "object",
		shape = "shelf",
		w = 2,
		d = 1,
		h = 6,
		price = 220,
		color = { 214, 220, 228 },
		material = "Metal",
	},
	{
		id = "fridge",
		category = "furniture",
		layer = "object",
		shape = "fridge",
		w = 1,
		d = 1,
		h = 7,
		price = 480,
		color = { 236, 244, 250 },
		material = "SmoothPlastic",
	},
	{
		id = "table",
		category = "furniture",
		layer = "object",
		shape = "table",
		w = 2,
		d = 2,
		h = 3,
		price = 140,
		color = { 150, 104, 64 },
		material = "Wood",
	},
	{
		id = "chair",
		category = "furniture",
		layer = "object",
		shape = "chair",
		w = 1,
		d = 1,
		h = 4,
		price = 45,
		color = { 214, 168, 52 },
		material = "SmoothPlastic",
	},
	-- Decoração
	{
		id = "plant",
		category = "decor",
		layer = "object",
		shape = "plant",
		w = 1,
		d = 1,
		h = 5,
		price = 60,
		color = { 64, 150, 82 },
		material = "Grass",
	},
	{
		id = "lamp",
		category = "decor",
		layer = "object",
		shape = "lamp",
		w = 1,
		d = 1,
		h = 8,
		price = 90,
		color = { 255, 214, 120 },
		material = "Neon",
	},
	{
		id = "bench",
		category = "decor",
		layer = "object",
		shape = "bench",
		w = 2,
		d = 1,
		h = 2.5,
		price = 95,
		color = { 120, 84, 52 },
		material = "Wood",
	},
	{
		id = "planter",
		category = "decor",
		layer = "object",
		shape = "planter",
		w = 2,
		d = 1,
		h = 2.5,
		price = 120,
		color = { 92, 98, 110 },
		material = "Concrete",
	},
}

local byId: { [string]: Item } = {}
for _, item in ITEMS do
	byId[item.id] = item
end

function Catalog.get(id: any): Item?
	if type(id) ~= "string" then
		return nil
	end
	return byId[id]
end

function Catalog.all(): { Item }
	return ITEMS
end

function Catalog.byCategory(category: Category): { Item }
	local list = {}
	for _, item in ITEMS do
		if item.category == category then
			table.insert(list, item)
		end
	end
	return list
end

return Catalog
