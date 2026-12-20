--!strict
--[[
	Assets: catálogo da biblioteca interna de assets do Empire Inc.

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
})

-- Biblioteca registrada. Vazia até a primeira importação auditada.
Assets.ENTRIES = {} :: { Entry }

function Assets.byKey(key: string): Entry?
	for _, entry in Assets.ENTRIES do
		if entry.key == key then
			return entry
		end
	end
	return nil
end

return Assets
