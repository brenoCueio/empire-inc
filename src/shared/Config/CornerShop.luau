--!strict
--[[
	CornerShop: cena piloto da fila 17, "loja de esquina ao entardecer"
	(só DEV/TESTE: montada no Modo de teste e pelo comando "dusk").

	Café-mercearia pequeno na parcela 3,0, encostado na rua: fachada de vitrines
	com porta dupla, toldos, calçada com mesas, postes e floreiras; dentro, caixa,
	gôndolas, geladeiras, café e vitrine de doces. Serve para medir o orçamento
	de peças e luzes no celular antes de ampliar a biblioteca. Módulo PURO.
]]

local CornerShop = {}

export type Entry = { i: string, x: number, z: number, f: number, r: number }

CornerShop.PARCELS = { "3,0" }

-- Prédio: x 62..73 (12 células = 48 studs), z 5..16 (12 células).
local X0, X1, Z0, Z1 = 62, 73, 5, 16

function CornerShop.entries(): { Entry }
	local list: { Entry } = {}
	local function add(i: string, x: number, z: number, r: number)
		table.insert(list, { i = i, x = x, z = z, f = 0, r = r })
	end

	-- Piso: lajes 4×4; calçada 2×2 na frente.
	for x = X0, X1, 4 do
		for z = Z0, Z1, 4 do
			add("floor_slab", x, z, 0)
		end
	end
	for x = 60, 76, 2 do
		for z = 1, 3, 2 do
			add("floor_sidewalk", x, z, 0)
		end
	end

	-- Fachada: vitrines largas, tijolo e porta dupla (66-67).
	add("wall_shopfront_wide", 62, Z0, 0)
	add("wall_brick", 65, Z0, 0)
	add("wall_door_double", 66, Z0, 0)
	add("wall_brick", 68, Z0, 0)
	add("wall_shopfront_wide", 69, Z0, 0)
	add("wall_brick", 72, Z0, 0)
	add("wall_brick", 73, Z0, 0)
	for x = X0, X1 do
		add("wall_brick", x, Z1, 2)
	end
	for z = Z0, Z1 do
		add("wall_brick", X0, z, 3)
		add("wall_brick", X1, z, 1)
	end

	-- Dentro: caixa perto da porta, gôndolas, geladeiras e café no fundo.
	add("checkout", 63, 7, 0)
	add("pastry_case", 70, 7, 0)
	add("shelf_wide", 63, 11, 0)
	add("shelf_store", 66, 11, 0)
	add("display_table", 70, 10, 0)
	add("fridge_drinks", 63, 15, 2)
	add("fridge_dairy", 66, 15, 2)
	add("coffee_machine", 70, 15, 2)
	add("menu_board", 72, 15, 2)
	add("hanging_plant", 72, 6, 0)
	add("basket_stack", 65, 6, 0)

	-- Fora: toldos sobre as vitrines, mesas, postes, floreiras e bancos.
	add("awning", 62, 4, 2)
	add("awning", 69, 4, 2)
	add("planter_box", 64, 2, 2)
	add("trash_bin", 68, 2, 2)
	add("parasol_table", 70, 1, 0)
	add("bench", 62, 1, 2)
	add("lantern_post", 61, 4, 0)
	add("lantern_post", 74, 4, 0)
	add("flower_bed", 72, 3, 2)
	add("bike_rack", 75, 7, 1)
	add("wall_lamp", 65, 4, 2)
	add("wall_lamp", 68, 4, 2)

	return list
end

return CornerShop
