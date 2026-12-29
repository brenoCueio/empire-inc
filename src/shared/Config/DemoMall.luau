--!strict
--[[
	DemoMall: shopping demonstrativo (docs/DEMO_MALL_PLAN.md), montado no
	Modo de teste com as mesmas regras do jogador (BuildService.devBuild).
	Só DEV/TESTE. Módulo PURO.

	Parte 1 (esta): estacionamento com 36 vagas, faixa de caminhão até a
	doca, calçada até a entrada, e o térreo: supermercado (4 caixas, 12
	gôndolas largas, geladeiras no fundo, depósito na doca), átrio de vidro
	com elevadores, café e banco, e a praça lateral. Os andares de cima
	entram nas partes 2 e 3.

	Coordenadas locais do território (célula de 4 studs; z = 0 encosta na
	avenida). Parcelas 1..3 × 0..1 (x 20..79, z 0..39).
]]

local DemoMall = {}

export type Entry = { i: string, x: number, z: number, f: number, r: number }

DemoMall.PARCELS = { "1,0", "2,0", "3,0", "1,1", "2,1", "3,1" }
DemoMall.FLOORS = 4

-- Prédio: x 32..67 (36 células = 144 studs), z 20..39 (80 studs).
local BX0, BX1, BZ0, BZ1 = 32, 67, 20, 39
-- Divisões do térreo: supermercado | átrio | café (frente) e banco (fundo).
local MARKET_X1 = 49
local ATRIUM_X1 = 57
local CAFE_Z1 = 29

function DemoMall.entries(): { Entry }
	local list: { Entry } = {}
	local function add(i: string, x: number, z: number, r: number?, f: number?)
		table.insert(list, { i = i, x = x, z = z, f = f or 0, r = r or 0 })
	end

	-- ---------------------------------------------------------- pisos
	for x = BX0, 47, 4 do
		for z = BZ0, BZ1, 4 do
			add("floor_slab", x, z)
		end
	end
	for z = BZ0, BZ1, 2 do
		add("floor_porcelain", 48, z)
	end
	for x = MARKET_X1 + 1, ATRIUM_X1, 4 do
		for z = BZ0, BZ1, 4 do
			add("floor_marble_big", x, z)
		end
	end
	for x = ATRIUM_X1 + 1, 65, 4 do
		for z = BZ0, BZ1, 4 do
			add(if z <= CAFE_Z1 then "floor_wood_big" else "floor_marble_big", x, z)
		end
	end
	for z = BZ0, BZ1, 2 do
		add(if z <= CAFE_Z1 then "floor_deck" else "floor_granite", 66, z)
	end
	-- Praça lateral (direita) em pedra portuguesa.
	for x = 68, 78, 2 do
		for z = BZ0, BZ1, 2 do
			add("floor_cobble", x, z)
		end
	end
	-- Calçada da avenida até a entrada (corredor de pedestres no meio do
	-- estacionamento).
	for x = 50, 54, 2 do
		for z = 0, 18, 2 do
			add("floor_sidewalk", x, z)
		end
	end
	-- Faixa de caminhão da avenida até a doca (lateral esquerda).
	for x = 23, 29, 3 do
		for z = 0, 36, 3 do
			add("road_3", x, z)
		end
	end

	-- ------------------------------------------------- estacionamento
	-- 3 fileiras × 12 vagas, com o corredor de pedestres livre no meio.
	for _, z in { 1, 8, 13 } do
		for _, x in { 32, 35, 38, 41, 44, 47, 56, 59, 62, 65, 68, 71 } do
			add("parking_spot", x, z)
		end
	end
	for _, z in { 3, 10, 16 } do
		add("lantern_post", 50, z)
		add("lantern_post", 56 - 1, z)
	end
	add("palm_tree", 74, 6)
	add("palm_tree", 74, 14)
	add("palm_tree", 77, 10)
	add("flower_bed", 75, 2)
	add("brand_pylon", 78, 1)
	add("billboard", 74, 18)
	add("cart_corral", 74, 9, 1)
	add("trash_bin", 49, 18)
	add("bollard", 50, 19)
	add("bollard", 55, 19)

	-- -------------------------------------------------------- fachada
	-- Supermercado: vitrines largas viradas para o estacionamento.
	for x = BX0, 47, 3 do
		add("wall_shopfront_wide", x, BZ0, 0)
	end
	-- Átrio: entrada principal com porta tripla de vidro.
	add("wall_glass", 50, BZ0, 0)
	add("wall_door_triple", 51, BZ0, 0)
	add("wall_glass", 54, BZ0, 0)
	add("wall_glass", 55, BZ0, 0)
	add("wall_glass", 56, BZ0, 0)
	add("wall_glass", 57, BZ0, 0)
	-- Café: vitrine para o estacionamento.
	for x = 58, 64, 3 do
		add("wall_shopfront_wide", x, BZ0, 0)
	end
	add("wall_glass", 67, BZ0, 0)
	-- Fundos.
	for x = BX0, BX1 do
		add("wall_brick", x, BZ1, 2)
	end
	-- Lateral esquerda (doca) e direita (praça).
	for z = BZ0, BZ1 do
		if z == 35 then
			add("dock_door", BX0, 35, 3)
		elseif z < 35 or z > 37 then
			add("wall_brick", BX0, z, 3)
		end
		if z <= CAFE_Z1 then
			add("wall_glass", BX1, z, 1)
		else
			add("wall_brick", BX1, z, 1)
		end
	end

	-- ---------------------------------------------------- divisórias
	-- Supermercado | átrio: dois arcos largos (entrada e saída) perto dos caixas.
	for z = BZ0, BZ1 do
		if z == 21 or z == 25 then
			add("wall_arch_wide", MARKET_X1, z, 1)
		elseif z ~= 22 and z ~= 26 then
			add(if z <= 30 then "wall_half_glass" else "wall_plaster", MARKET_X1, z, 1)
		end
	end
	-- Átrio | café e banco: um arco para cada.
	for z = BZ0, BZ1 do
		if z == 23 or z == 33 then
			add("wall_arch_wide", ATRIUM_X1, z, 1)
		elseif z ~= 24 and z ~= 34 then
			add(if z <= CAFE_Z1 then "wall_half_glass" else "wall_plaster", ATRIUM_X1, z, 1)
		end
	end
	-- Café | banco.
	for x = ATRIUM_X1 + 1, BX1 do
		add("wall_plaster", x, CAFE_Z1, 2)
	end

	-- --------------------------------------------------- supermercado
	-- 4 caixas na frente (fila para dentro da loja).
	for _, x in { 34, 38, 42, 46 } do
		add("checkout", x, 23, 0)
	end
	add("basket_stack", 33, 21)
	add("basket_stack", 48, 21)
	-- 12 gôndolas largas em 3 fileiras, corredor central em x = 40.
	for _, z in { 27, 30, 33 } do
		for _, x in { 34, 37, 41, 44 } do
			add("shelf_wide", x, z, 0)
		end
	end
	-- Geladeiras no fundo, viradas para a loja.
	add("fridge", 34, 38, 2)
	add("fridge_drinks", 37, 38, 2)
	add("fridge_dairy", 40, 38, 2)
	add("fridge_drinks", 43, 38, 2)
	add("fridge", 46, 38, 2)
	-- Depósito junto à doca.
	add("pallet_rack", 33, 27, 1)
	add("pallet_rack", 33, 31, 1)
	add("pallet", 48, 35)
	add("pallet", 48, 36)
	add("ceiling_light_linear", 40, 28)
	add("ceiling_light_linear", 40, 34)

	-- ----------------------------------------------------------- átrio
	add("elevator", 51, 37)
	add("elevator", 55, 37)
	add("directory_totem", 50, 24)
	add("plant_big", 50, 22)
	add("plant_big", 57 - 0, 22)
	add("bench", 51, 30, 1)
	add("bench", 55, 30, 3)
	add("plant_big", 53, 33)
	add("floor_clock", 50, 35)
	-- Sem luminária de teto no átrio: ele não tem laje em cima (ficaria
	-- solta no ar); a luz vem do vidro e das lojas.
	add("lamp", 50, 33)
	add("lamp", 57, 33)
	add("wall_fountain", 52, 36, 0)

	-- ------------------------------------------------------------ café
	add("coffee_machine", 59, 28, 2)
	add("pastry_case", 62, 28, 2)
	add("menu_board", 65, 28, 2)
	for _, spot in { { 59, 22 }, { 62, 22 }, { 59, 25 }, { 62, 25 }, { 65, 25 } } do
		add("bistro_set", spot[1], spot[2], 0)
	end
	add("plant", 66, 21)
	add("ceiling_light", 61, 24)

	-- ----------------------------------------------------------- banco
	for _, x in { 59, 62, 65 } do
		add("bank_teller", x, 38, 2)
	end
	add("vault_door", 66, 31, 1)
	add("atm", 58, 31, 1)
	add("atm", 58, 32, 1)
	add("queue_stanchion", 61, 35)
	add("queue_stanchion", 63, 35)
	add("bench", 61, 31)
	add("plant", 66, 34)
	add("ceiling_light", 62, 34)

	-- ----------------------------------------------------------- praça
	add("fountain", 72, 28)
	for _, spot in { { 69, 22 }, { 75, 22 }, { 69, 34 }, { 75, 34 } } do
		add("parasol_table", spot[1], spot[2])
	end
	add("tree_bench", 72, 36)
	add("tree_bench", 72, 21)
	add("flower_bed", 69, 30)
	add("flower_bed", 76, 30)
	add("lantern_post", 68, 27)
	add("lantern_post", 78, 27)
	add("lantern_post", 68, 38)
	add("lantern_post", 78, 38)

	-- ------------------------------------------------------------ doca
	add("pallet", 30, 37)
	add("road_barrier", 22, 38)

	-- Teto do supermercado, do café e do banco (laje do 2º piso). O átrio
	-- fica aberto até a parte 2, que põe a galeria em volta do vão.
	for x = BX0, 47, 4 do
		for z = BZ0, BZ1, 4 do
			add("floor_slab", x, z, 0, 1)
		end
	end
	for z = BZ0, BZ1, 2 do
		add("floor_porcelain", 48, z, 0, 1)
	end
	for x = ATRIUM_X1 + 1, 65, 4 do
		for z = BZ0, BZ1, 4 do
			add("floor_slab", x, z, 0, 1)
		end
	end
	for z = BZ0, BZ1, 2 do
		add("floor_porcelain", 66, z, 0, 1)
	end

	-- Letreiros das lojas sobre a fachada (lado de fora).
	add("store_sign_market", 39, 19, 0)
	add("store_sign_cafe", 60, 19, 0)
	add("store_sign_bank", 64, 19, 0)

	return list
end

return DemoMall
