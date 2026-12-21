--!strict
--[[
	Catalog: catálogo único de itens que o jogador compra e coloca no terreno.

	Um item novo = uma entrada nesta tabela + nome e descrição em Strings
	("item.<id>" e "desc.<id>").
	Nenhum serviço precisa mudar. Preços ficam aqui para serem ajustados sem
	mexer em código (ver GDD, "Economia central").

	Medidas:
	- w, d: tamanho em células da grade (1 célula = City.CELL studs) com r = 0.
	- h: altura em studs (só visual).
	- layer: "floor" (pisos), "edge" (paredes, na borda da célula) ou
	  "object" (o resto). Piso, parede e objeto convivem na mesma célula;
	  dois do mesmo layer não. Medidas seguem Config/Dimensions.
	- shape: como o ItemModel desenha o item (formas simples, visual próprio).
	- color: RGB 0-255. material: nome de Enum.Material.
	Módulo PURO (testado com Lune).
]]

export type Category =
	"floors"
	| "walls"
	| "circulation"
	| "store"
	| "logistics"
	| "furniture"
	| "decor"
export type Layer = "floor" | "object" | "edge"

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
	-- Chave em Config/Assets: usa o modelo auditado da biblioteca, se existir.
	asset: string?,
	-- Escadas: false tira o corrimão.
	rails: boolean?,
}

local Catalog = {}

Catalog.CATEGORIES =
	{ "floors", "walls", "circulation", "store", "logistics", "furniture", "decor" } :: { Category }

local ITEMS: { Item } = {
	-- Estrutura
	{
		id = "floor_concrete",
		category = "floors",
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
		category = "floors",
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
		category = "floors",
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
		category = "floors",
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
		category = "floors",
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
		category = "walls",
		layer = "edge",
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
		category = "walls",
		layer = "edge",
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
		category = "walls",
		layer = "edge",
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
		category = "walls",
		layer = "edge",
		shape = "halfWall",
		w = 1,
		d = 1,
		h = 3.5,
		price = 35,
		color = { 52, 62, 92 },
		material = "SmoothPlastic",
	},
	{
		id = "stairs",
		category = "circulation",
		layer = "object",
		shape = "stairs",
		special = "stairs",
		w = 2,
		d = 4,
		h = 12,
		price = 600,
		color = { 150, 156, 168 },
		material = "Concrete",
	},
	{
		id = "elevator",
		category = "circulation",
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
		asset = "furniture.counter",
		category = "store",
		layer = "object",
		shape = "counter",
		w = 2,
		d = 1,
		h = 4.2,
		price = 350,
		color = { 40, 52, 84 },
		material = "SmoothPlastic",
	},
	{
		id = "shelf",
		asset = "furniture.shelf",
		category = "store",
		layer = "object",
		shape = "shelf",
		w = 2,
		d = 1,
		h = 5.6,
		price = 220,
		color = { 214, 220, 228 },
		material = "Metal",
	},
	{
		id = "fridge",
		asset = "furniture.fridge",
		category = "store",
		layer = "object",
		shape = "fridge",
		w = 3,
		d = 1,
		h = 6.5,
		price = 1_200,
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
		h = 2.8,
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
	-- Novos no catálogo inicial (R1)
	{
		id = "floor_carpet",
		category = "floors",
		layer = "floor",
		shape = "floor",
		w = 1,
		d = 1,
		h = 0.2,
		price = 35,
		color = { 150, 40, 48 },
		material = "Fabric",
	},
	{
		id = "floor_marble_big",
		category = "floors",
		layer = "floor",
		shape = "floor",
		w = 4,
		d = 4,
		h = 0.2,
		price = 560,
		color = { 238, 238, 232 },
		material = "Marble",
	},
	{
		id = "wall_brick",
		category = "walls",
		layer = "edge",
		shape = "wall",
		w = 1,
		d = 1,
		h = 12,
		price = 80,
		color = { 168, 84, 62 },
		material = "Brick",
	},
	{
		id = "wall_glass",
		category = "walls",
		layer = "edge",
		shape = "wallWindow",
		w = 1,
		d = 1,
		h = 12,
		price = 150,
		color = { 52, 56, 66 },
		material = "Metal",
	},
	{
		id = "shelf_wide",
		asset = "furniture.shelf",
		category = "store",
		layer = "object",
		shape = "shelf",
		w = 3,
		d = 1,
		h = 5.6,
		price = 320,
		color = { 238, 232, 220 },
		material = "SmoothPlastic",
	},
	{
		id = "display_table",
		category = "store",
		layer = "object",
		shape = "table",
		w = 2,
		d = 2,
		h = 3.2,
		price = 260,
		color = { 238, 232, 220 },
		material = "SmoothPlastic",
	},
	{
		id = "checkout",
		asset = "furniture.counter",
		category = "store",
		layer = "object",
		shape = "counter",
		w = 3,
		d = 1,
		h = 4.2,
		price = 600,
		color = { 24, 32, 56 },
		material = "SmoothPlastic",
	},
	{
		id = "desk",
		category = "furniture",
		layer = "object",
		shape = "table",
		w = 2,
		d = 1,
		h = 2.8,
		price = 180,
		color = { 52, 56, 66 },
		material = "SmoothPlastic",
	},
	{
		id = "sofa",
		category = "furniture",
		layer = "object",
		shape = "bench",
		w = 3,
		d = 1,
		h = 2.5,
		price = 240,
		color = { 74, 120, 200 },
		material = "Fabric",
	},
	{
		id = "plant_big",
		category = "decor",
		layer = "object",
		shape = "plant",
		w = 1,
		d = 1,
		h = 6,
		price = 110,
		color = { 46, 128, 64 },
		material = "Grass",
	},
	-- Revisão de escala e logística
	{
		id = "wall_door_double",
		category = "walls",
		layer = "edge",
		shape = "wallDoor",
		w = 2,
		d = 1,
		h = 12,
		price = 260,
		color = { 238, 232, 220 },
		material = "SmoothPlastic",
	},
	{
		id = "stairs_wood",
		category = "circulation",
		layer = "object",
		shape = "stairs",
		special = "stairs",
		w = 2,
		d = 4,
		h = 12,
		price = 750,
		color = { 150, 104, 64 },
		material = "WoodPlanks",
	},
	{
		id = "stairs_open",
		category = "circulation",
		layer = "object",
		shape = "stairs",
		special = "stairs",
		rails = false,
		w = 2,
		d = 4,
		h = 12,
		price = 450,
		color = { 196, 196, 190 },
		material = "Concrete",
	},
	{
		-- Porta de garagem industrial de aço (na parede). Por dentro fica a área
		-- de recebimento onde as caixas chegam empilhadas.
		id = "dock_door",
		category = "logistics",
		layer = "edge",
		shape = "dockDoor",
		w = 3,
		d = 1,
		h = 12,
		price = 1_500,
		color = { 128, 136, 148 },
		material = "Metal",
	},
	{
		id = "loading_dock",
		category = "logistics",
		layer = "object",
		shape = "dock",
		w = 3,
		d = 2,
		h = 4,
		price = 1_800,
		color = { 150, 156, 168 },
		material = "Concrete",
	},
	{
		id = "parking_spot",
		category = "logistics",
		layer = "floor",
		shape = "parking",
		w = 3,
		d = 5,
		h = 0.2,
		price = 300,
		color = { 52, 56, 66 },
		material = "Asphalt",
	},
	{
		id = "pallet_rack",
		category = "logistics",
		layer = "object",
		shape = "rack",
		w = 3,
		d = 1,
		h = 9,
		price = 900,
		color = { 40, 80, 170 },
		material = "Metal",
	},
	{
		id = "pallet",
		category = "logistics",
		layer = "object",
		shape = "pallet",
		w = 1,
		d = 1,
		h = 3,
		price = 120,
		color = { 196, 150, 100 },
		material = "Cardboard",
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
