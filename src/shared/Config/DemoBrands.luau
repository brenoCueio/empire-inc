--!strict
--[[
	DemoBrands: vitrine das marcas no Modo de teste (docs/qa/v50-marcas). Um pátio
	aberto com a açaiteria funcionando, as peças da marca e um expositor para cada
	tipo de embalagem, tudo de frente para o fundo do terreno (+Z), com corredor
	para a câmera chegar perto. Só DEV/TESTE. Módulo PURO.

	Coordenadas locais do território (célula de 4 studs). Parcelas 2,0 e 2,1.
]]

local DemoBrands = {}

export type Entry = { i: string, x: number, z: number, f: number, r: number }
export type Spot = {
	key: string,
	x: number, -- célula da peça
	z: number,
	shift: number?, -- centro do quadro, em studs para a direita da peça
	dist: number, -- studs entre a peça e a câmera
	up: number, -- altura da câmera
	at: number, -- altura para onde ela olha
}

DemoBrands.PARCELS = { "2,0", "2,1" }
DemoBrands.FLOORS = 1

-- Produto de cada expositor por seção, pela célula.
DemoBrands.GOODS = table.freeze({
	["49,3"] = { "acai_party_bucket" },
	["41,13"] = { "fashion_tshirt_m" },
	["44,13"] = { "fashion_dress_m" },
	["47,13"] = { "fashion_jeans_m" },
	["50,13"] = { "fashion_sneakers_40" },
	["53,13"] = { "fashion_sneakers_42" },
	["41,18"] = { "hammer_std_brisol" },
	["42,18"] = { "screwdriver_set_6un_aurel" },
	["44,18"] = { "measuring_tape_5m_brisol" },
	["45,18"] = { "duct_tape_10m_aurel" },
	["47,18"] = { "part_tire" },
	["48,18"] = { "part_battery" },
	["50,18"] = { "part_oil" },
	["51,18"] = { "part_wiper" },
	["57,18"] = { "soda_can" },
} :: { [string]: { string } })

-- Cada clique no botão do painel Dev leva ao próximo.
DemoBrands.SPOTS = table.freeze({
	{ key = "counter", x = 42, z = 3, dist = 9, up = 5, at = 3 },
	{ key = "kiosk", x = 45, z = 2, dist = 14, up = 6, at = 5 },
	{ key = "freezer", x = 49, z = 3, dist = 10, up = 5, at = 3.4 },
	{ key = "signs", x = 53, z = 3, shift = 2, dist = 15, up = 6, at = 5 },
	-- Do alto: a fila fica na frente do caixa.
	{ key = "checkout", x = 42, z = 8, dist = 9, up = 13, at = 2 },
	{ key = "tables", x = 49, z = 8, shift = 6, dist = 12, up = 7, at = 2 },
	{ key = "shirts", x = 41, z = 13, dist = 7, up = 4, at = 3 },
	{ key = "dresses", x = 44, z = 13, dist = 7, up = 4, at = 3 },
	{ key = "folded", x = 47, z = 13, dist = 7, up = 5, at = 2 },
	{ key = "shoes", x = 50, z = 13, dist = 7, up = 4, at = 3 },
	{ key = "shoewall", x = 53, z = 13, dist = 7, up = 4, at = 3 },
	{ key = "tools", x = 41, z = 18, shift = 2, dist = 6, up = 3.4, at = 2.5 },
	{ key = "tapes", x = 44, z = 18, shift = 2, dist = 6, up = 3.4, at = 2.5 },
	{ key = "tires", x = 47, z = 18, shift = 2, dist = 6, up = 3.4, at = 2.5 },
	{ key = "oil", x = 50, z = 18, shift = 2, dist = 6, up = 3.4, at = 2.5 },
	{ key = "drinks", x = 57, z = 18, dist = 8.5, up = 4, at = 3.4 },
	{ key = "facade", x = 47, z = 23, shift = -9, dist = 19, up = 6, at = 6 },
	{ key = "moto", x = 41, z = 28, shift = 3, dist = 9, up = 4, at = 2.5 },
	{ key = "trucks", x = 46, z = 28, shift = 11, dist = 24, up = 8, at = 4 },
} :: { Spot })

-- Piso e fachada das vitrines do Modo de teste (usada também por DemoEquip).
function DemoBrands.shell(): { Entry }
	local list: { Entry } = {}
	local function add(i: string, x: number, z: number, r: number?)
		table.insert(list, { i = i, x = x, z = z, f = 0, r = r or 0 })
	end
	for x = 40, 56, 4 do
		for z = 0, 36, 4 do
			add("floor_slab", x, z)
		end
	end
	-- Vidro e porta do lado da rua: sem porta a loja não abre.
	for x = 42, 57 do
		if x == 50 then
			add("wall_door_double", x, 1)
		elseif x ~= 51 then
			add("wall_glass", x, 1)
		end
	end
	return list
end

function DemoBrands.entries(): { Entry }
	local list = DemoBrands.shell()
	local function add(i: string, x: number, z: number, r: number?)
		table.insert(list, { i = i, x = x, z = z, f = 0, r = r or 0 })
	end
	-- Açaiteria.
	add("bigacai_station", 42, 3)
	add("bigacai_kiosk", 45, 2)
	add("bigacai_freezer", 49, 3)
	add("bigacai_order_sign", 52, 3)
	add("bigacai_menu", 53, 3)
	add("bigacai_totem", 54, 3)
	add("bigacai_banner", 55, 3)
	add("bigacai_panel", 56, 3)
	add("checkout", 42, 8)
	add("basket_stack", 46, 8)
	add("bigacai_table", 49, 8)
	add("bigacai_table", 52, 8)
	add("bigacai_parasol", 55, 8)
	add("bigacai_giant_cup", 58, 8)
	-- Roupas e calçados.
	add("clothes_rack", 41, 13)
	add("clothes_wall", 44, 13)
	add("clothes_table", 47, 13)
	add("shoe_shelf", 50, 13)
	add("shoe_wall", 53, 13)
	-- Ferramentas, autopeças e bebidas.
	-- Ponta de gôndola: 24 unidades grandes, com o rótulo legível (na gôndola larga
	-- cada uma tem um terço de stud; teste de tela aa9d6de).
	for _, x in { 41, 42, 44, 45, 47, 48, 50, 51 } do
		add("gondola_end", x, 18)
	end
	add("fridge_drinks", 57, 18)
	-- Fachada, parede da marca, letreiro e veículos parados.
	add("bigacai_sign", 41, 23)
	add("bigacai_wall", 45, 23)
	add("bigacai_facade", 47, 23)
	-- De lado: é onde fica a marca.
	add("bigacai_moto", 41, 28, 1)
	add("bigacai_backpack", 43, 28)
	add("bigacai_van", 46, 28, 1)
	add("bigacai_truck", 51, 28, 1)
	return list
end

return table.freeze(DemoBrands)
