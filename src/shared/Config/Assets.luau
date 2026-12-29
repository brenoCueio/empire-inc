--!strict
--[[
	Assets: catálogo da biblioteca interna de assets do Empire Tycoon Inc.

	Cada modelo externo (Toolbox / Creator Store) ou próprio que o jogo usa
	precisa estar registrado aqui ANTES de ser usado, com origem e licença.
	Os arquivos .rbxm ficam em assets/<Categoria>/<Nome>.rbxm e o Rojo os
	coloca em ReplicatedStorage.AssetLibrary.<Categoria>.<Nome>.

	Regras (ver docs/ASSETS.md):
	- Só assets gratuitos com uso comercial permitido, ou próprios.
	- Nenhum script dentro do .rbxm: o teste AssetsSpec falha se houver.
	- Sistemas críticos (economia, compras, salvamento, segurança, posse de
	  terrenos) nunca vêm de assets externos.
	- Se o arquivo não existir, o jogo usa o modelo procedural (fallback),
	  então nada quebra ao trocar de computador ou reconstruir pelo Rojo.
	Módulo PURO.
]]

export type Source = "own" | "toolbox" | "creator-store"

export type Entry = {
	key: string, -- usado no código, ex.: "nature.tree"
	category: string, -- pasta em assets/ (Nature, Props, Buildings, Vehicles, Furniture)
	name: string, -- nome do arquivo sem .rbxm
	source: Source,
	assetId: number?, -- id no Roblox (Toolbox/Creator Store)
	creator: string?, -- autor original
	license: string, -- ex.: "Roblox Creator Store (uso em experiências)" ou "Próprio"
	url: string?,
	reviewedBy: string,
	reviewedAt: string, -- AAAA-MM-DD
	scriptsRemoved: number, -- quantos scripts foram tirados na auditoria
	notes: string?,
}

local Assets = {}

Assets.CATEGORIES = table.freeze({ "Nature", "Props", "Buildings", "Vehicles", "Furniture" })

-- Origens aceitas. Qualquer outra é recusada pelo teste.
Assets.SOURCES = table.freeze({ own = true, toolbox = true, ["creator-store"] = true })

-- Chaves que o código já sabe usar (com fallback procedural).
Assets.SLOTS = table.freeze({
	"nature.tree", -- árvores das ruas, praça e parques
	"nature.treeAlt",
	"nature.bush",
	"nature.rock",
	"props.streetLamp",
	"props.bench",
	"buildings.houseA",
	"buildings.houseB",
	"buildings.houseC",
	"vehicles.carA",
	"vehicles.carB",
	"vehicles.carC",
	"furniture.shelf",
	"furniture.counter",
	"furniture.fridge",
	-- Vagas da lista de importação (docs/qa/ROTEIRO_ASSETS.md). Sem arquivo,
	-- o item usa o modelo procedural.
	"furniture.freezer",
	"furniture.atm",
	"furniture.rack",
	"props.cart",
	"props.awning",
	"props.pallet",
	"nature.pottedPlant",
	-- Terceiro pacote: carros do kit do Roblox (trânsito e clientes). A van e a
	-- picape ficam na biblioteca até a frota usar a carroceria pronta.
	"vehicles.carD",
	"vehicles.carE",
	"vehicles.van",
	"vehicles.pickup",
	-- Quarto pacote: geladeiras, gôndolas, cestas e caminhão baú de outros
	-- criadores, trazidos pela Caixa de ferramentas do Studio. Ficam na biblioteca
	-- até o catálogo escolher entre eles e os modelos atuais.
	"furniture.fridgeSoda",
	"furniture.fridgeMilk",
	"furniture.shelfStore",
	"furniture.shelfFood",
	"props.basket",
	"props.basketRed",
	"vehicles.truck",
})

local LICENSE = "Roblox Creator Store (modelo gratuito, uso em experiências)"
local REVIEWER = "Claude"
local DATE = "2026-12-20"
local DATE_2 = "2026-12-28" -- segundo pacote (lista de prioridade A) e terceiro (veículos)

local function store(
	key: string,
	category: string,
	name: string,
	assetId: number,
	creator: string,
	scriptsRemoved: number,
	notes: string?,
	reviewedAt: string?
): Entry
	return {
		key = key,
		category = category,
		name = name,
		source = "creator-store",
		assetId = assetId,
		creator = creator,
		license = LICENSE,
		url = `https://create.roblox.com/store/asset/{assetId}`,
		reviewedBy = REVIEWER,
		reviewedAt = reviewedAt or DATE,
		scriptsRemoved = scriptsRemoved,
		notes = notes,
	}
end

-- Biblioteca registrada. Primeiro pacote (importação auditada de 2026-12-20).
-- Casas A e B: os primeiros candidatos (616 e 1364 peças) passavam do limite de
-- 300 e foram trocados por modelos mais leves.
Assets.ENTRIES = {
	store(
		"buildings.houseA",
		"Buildings",
		"HouseA",
		8881398029,
		"roblox_user_275228624",
		0,
		"Small House, 167 peças"
	),
	store(
		"buildings.houseB",
		"Buildings",
		"HouseB",
		4981073436,
		"Hey_ItsJohn",
		0,
		"Low Poly House 1, 276 peças"
	),
	store("nature.tree", "Nature", "Tree", 4893246329, "Abishpc", 0, "Low Poly Tree, 3 peças"),
	store(
		"nature.treeAlt",
		"Nature",
		"TreeAlt",
		3287226226,
		"akbarbinta",
		0,
		"Low-Poly Tree, 2 peças"
	),
	store("nature.bush", "Nature", "Bush", 8647777369, "Seespotbyte", 0, "1 peça"),
	store("nature.rock", "Nature", "Rock", 4038061999, "FinisMaps", 0, "9 peças"),
	store(
		"props.streetLamp",
		"Props",
		"StreetLamp",
		15472204631,
		"BryanROBLOXgamer10",
		0,
		"Street Lamp Light, 4 peças"
	),
	store(
		"props.bench",
		"Props",
		"Bench",
		185280084,
		"Carollicious",
		0,
		"Generic Park Bench, 10 peças"
	),
	store(
		"buildings.houseC",
		"Buildings",
		"HouseC",
		10651759353,
		"DogeABit",
		0,
		"Small Modern House, 163 peças"
	),
	store(
		"vehicles.carA",
		"Vehicles",
		"CarA",
		14215126016,
		"Roblox Resources",
		14,
		"Car, 75 peças; scripts de direção removidos (decorativo)"
	),
	store("vehicles.carB", "Vehicles", "CarB", 2221955477, "IMHYPERNINJA", 0, "Car model, 1 peça"),
	store(
		"vehicles.carC",
		"Vehicles",
		"CarC",
		11573553721,
		"ArtiDemonBoy",
		0,
		"Car (Mesh), 3 peças"
	),
	store(
		"furniture.shelf",
		"Furniture",
		"Shelf",
		2770430570,
		"Atarki",
		0,
		"Store Shelf, 12 peças"
	),
	store(
		"furniture.counter",
		"Furniture",
		"Counter",
		8509855137,
		"oceanicwavss",
		0,
		"Counter and Cash Register, 35 peças"
	),
	store(
		"furniture.fridge",
		"Furniture",
		"Fridge",
		11660374924,
		"hx_xr3i",
		0,
		"Fridges for Convenience Store, 72 peças"
	),
	-- Segundo pacote (2026-12-28): limpos no Studio (sem scripts, assentos,
	-- texturas repetidas e avisos), virados para +Z e com o pivô na base.
	store(
		"furniture.freezer",
		"Furniture",
		"Freezer",
		10784955262,
		"pretztailz",
		0,
		"GASA4 Ice Cream Freezer, 94 peças; bilhete de defeito removido",
		DATE_2
	),
	store(
		"furniture.atm",
		"Furniture",
		"Atm",
		16392449897,
		"two_blacktea",
		0,
		"ATM machine, 20 peças; sem marca de banco",
		DATE_2
	),
	store(
		"furniture.rack",
		"Furniture",
		"PalletRack",
		75551392146474,
		"JEFFY19245",
		0,
		"Industrial Shelf, 40 peças; 360 texturas removidas; 10 caixas do Cardboard Box 12084344112",
		DATE_2
	),
	store(
		"props.cart",
		"Props",
		"CartRow",
		440060223,
		"UltimatDragon4",
		0,
		"Shopping Cart, 2 carrinhos encaixados e baia própria, 60 peças; assentos removidos",
		DATE_2
	),
	store(
		"props.awning",
		"Props",
		"Awning",
		6198115651,
		"Abnextro",
		0,
		"Store Awning, 4 peças; postes próprios para ficar em pé",
		DATE_2
	),
	store(
		"props.pallet",
		"Props",
		"PalletBoxes",
		123396936487456,
		"RustyPeanuts3",
		0,
		"Pallet (Large, Wooden), 28 peças; 5 caixas do Cardboard Box 12084344112, de NickiBreeki",
		DATE_2
	),
	store(
		"nature.pottedPlant",
		"Nature",
		"PottedPlant",
		15415467,
		"farinhimlich",
		0,
		"Potted Plant, 5 peças",
		DATE_2
	),
	-- Terceiro pacote (2026-12-28): kit de veículos do próprio Roblox. Ficou só a
	-- carroceria visível; chassi, assentos, scripts, sons, GUIs e restrições saíram.
	store(
		"vehicles.carD",
		"Vehicles",
		"CarD",
		6418239833,
		"Roblox",
		14,
		"Sedan (white), 40 peças; frente em -Z",
		DATE_2
	),
	store(
		"vehicles.carE",
		"Vehicles",
		"CarE",
		6418239833,
		"Roblox",
		14,
		"Sedan (black), 40 peças; frente em -Z",
		DATE_2
	),
	store(
		"vehicles.van",
		"Vehicles",
		"Van",
		6433316269,
		"Roblox",
		14,
		"Van (white), 26 peças; frente em -Z; a frota ainda usa o modelo próprio",
		DATE_2
	),
	store(
		"vehicles.pickup",
		"Vehicles",
		"Pickup",
		6418225759,
		"Roblox",
		14,
		"Pickup Truck (blue), 41 peças; frente em -Z; a frota ainda usa o modelo próprio",
		DATE_2
	),
	-- Quarto pacote (2026-12-28): inseridos pela Caixa de ferramentas (o
	-- InsertService recusa modelos de outros criadores), limpos no Lune: sem
	-- scripts, câmeras, soldas e decalques; frente em +Z (caminhão em -Z, como os
	-- carros) e pivô na base.
	store(
		"furniture.fridgeSoda",
		"Furniture",
		"SodaFridge",
		10821124288,
		"pretztailz",
		0,
		"GASA4 Soda Fridge, 72 peças; etiquetas $0.99",
		DATE_2
	),
	store(
		"furniture.fridgeMilk",
		"Furniture",
		"FridgeMilk",
		10821636591,
		"pretztailz",
		0,
		"GASA4 Milk Fridge, 72 peças; etiquetas $0.99",
		DATE_2
	),
	store(
		"furniture.shelfStore",
		"Furniture",
		"StoreShelf",
		5452093753,
		"jrex78",
		0,
		"Store Shelf, 27 peças",
		DATE_2
	),
	store(
		"furniture.shelfFood",
		"Furniture",
		"ShelfFood",
		10463197885,
		"imliamob",
		0,
		"Store Shelf w/ Food, 5 peças; câmera removida",
		DATE_2
	),
	store(
		"props.basket",
		"Props",
		"Basket",
		112327883845967,
		"NoNa99",
		0,
		"4 Ceste Plastica Color, 4 peças",
		DATE_2
	),
	store(
		"props.basketRed",
		"Props",
		"BasketRed",
		3354789028,
		"Ben123654",
		0,
		"Red Basket, 2 peças",
		DATE_2
	),
	store(
		"vehicles.truck",
		"Vehicles",
		"Truck",
		7170735914,
		"alosks",
		0,
		"Mesh Box Truck, 4 peças; decalque e soldas removidos; frente em -Z",
		DATE_2
	),
} :: { Entry }
function Assets.byKey(key: string): Entry?
	for _, entry in Assets.ENTRIES do
		if entry.key == key then
			return entry
		end
	end
	return nil
end

return Assets
