--!strict
--[[
	DemoMall: shopping demonstrativo (docs/DEMO_MALL_PLAN.md), montado no
	Modo de teste com as mesmas regras do jogador (BuildService.devBuild).
	Só DEV/TESTE. Módulo PURO.

	Parte 1: estacionamento com 40 vagas ligadas à avenida por ruas
	internas (9 no segundo piso, com rampa e escada), rua lateral até a doca, calçada até a entrada, e o térreo: supermercado (4 caixas, 12
	gôndolas largas, geladeiras no fundo, depósito na doca), átrio de vidro
	com elevadores, café e banco, e a praça lateral.
	Parte 2: 2º piso com galeria em volta do vão do átrio, escada rolante,
	6 lojas (moda, joalheria, eletrônicos, sorveteria, açaí, departamentos),
	pele de vidro na fachada, cobertura e entrada com marquise, colunas,
	letreiro da marca e luz de fachada.
	Parte 3: praça de alimentação na ala da direita do 2º piso; 3º piso com
	restaurante (12 mesas, cozinha aberta) e cinema (6 fileiras); 4º piso com
	academia e escritório; terraço na cobertura. Escadas no saguão ligam
	todos os andares (o elevador sozinho não conta para a regra de acesso).

	Coordenadas locais do território (célula de 4 studs; z = 0 encosta na
	avenida). Parcelas 1..3 × 0..1 (x 20..79, z 0..39).
]]

local DemoMall = {}

export type Entry = { i: string, x: number, z: number, f: number, r: number }

DemoMall.PARCELS = { "1,0", "2,0", "3,0", "1,1", "2,1", "3,1", "4,0" }
DemoMall.FLOORS = 5
-- Atalhos do Modo de teste ("Ir ao ponto"): a peça e o andar de cada lugar
-- que a tela precisa ver. Teste a1621de: andando, a sessão não achava o
-- drive-thru, a padaria nem as cadeiras do restaurante.
DemoMall.SPOTS = table.freeze({
	{ key = "market", id = "checkout", f = 0 },
	{ key = "cafe", id = "coffee_machine", f = 0 },
	{ key = "bank", id = "atm", f = 0 },
	{ key = "fashion", id = "clothes_rack", f = 1 },
	{ key = "jewelry", id = "jewel_case", f = 1 },
	{ key = "electronics", id = "demo_table", f = 1 },
	{ key = "acai", id = "acai_station", f = 1 },
	{ key = "restaurant", id = "chair", f = 2 },
	{ key = "bakery", id = "oven_industrial", f = 2 },
	{ key = "kitchen", id = "kitchen_line", f = 2 },
	{ key = "cinema", id = "cinema_seats", f = 2 },
	{ key = "gym", id = "treadmill", f = 3 },
	{ key = "office", id = "l_desk_top", f = 3 },
	{ key = "terrace", id = "sun_lounger", f = 4 },
	{ key = "drivethru", id = "drive_window", f = 0 },
	{ key = "fuel", id = "gas_pump", f = 0 },
	{ key = "parking", id = "parking_kiosk", f = 0 },
})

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
	-- ------------------------------------------- ruas e estacionamento
	-- Rua da frente (z 0..2), ligada à avenida pela rampa do meio-fio, e rua
	-- interna (z 13..15). As duas cruzam o corredor de pedestres do meio.
	for x = 23, 71, 3 do
		add("road_3", x, 0)
	end
	for x = 32, 71, 3 do
		add("road_3", x, 13)
	end
	-- Rua lateral até a doca (caminhões) e as vagas da esquerda.
	for z = 3, 33, 6 do
		add("road_6", 26, z)
	end
	-- Duas fileiras de costas uma para a outra: a da frente entra pela rua da
	-- frente, a de trás pela rua interna. 24 vagas.
	for _, x0 in { 32, 38, 44, 56, 62, 68 } do
		for _, row in { { 3, 0 }, { 8, 2 } } do
			add("asphalt_dark_lot", x0, row[1])
			add("parking_spot", x0, row[1], row[2])
			add("parking_spot", x0 + 3, row[1], row[2])
		end
	end
	-- Mais 7 vagas ao longo da rua lateral; a rampa ocupa z 9..18.
	for _, z in { 3, 22, 28 } do
		add("asphalt_dark_lot", 21, z, 1)
		add("parking_spot", 21, z, 1)
		add("parking_spot", 21, z + 3, 1)
	end
	add("asphalt_dark_lot", 20, 34)
	add("parking_spot", 21, 34, 1)
	-- Pé da rampa e da escada que sobem para o segundo piso de vagas.
	add("asphalt_dark_3", 23, 19)
	add("asphalt_dark_3", 20, 19)
	add("asphalt_dark_3", 20, 16)
	-- Drive-thru na parcela da direita: entra e sai pela rua da frente, sobe
	-- pela pista de fora (totem), passa pelas janelas em cima e desce.
	for x = 80, 95, 3 do
		add("road_3", x, 0)
	end
	for z = 3, 9, 3 do
		add("road_3", 92, z)
	end
	for x = 80, 89, 3 do
		add("road_3", x, 9)
	end
	add("road_3", 80, 3)
	add("road_3", 80, 6)
	add("drive_menu", 91, 5, 3)
	-- Serviços do posto com entrada pela mesma rua: recarga e lavagem.
	for _, x in { 86, 95 } do
		add("road_3", x, 3)
		add("road_3", x, 6)
	end
	add("fuel_bay", 86, 3)
	add("ev_charger", 89, 5, 3)
	add("wash_bay", 95, 3)
	add("road_3", 83, 3)
	add("road_3", 83, 6)
	add("fuel_bay", 83, 3)
	add("car_vacuum", 83, 8, 2)
	add("drive_pay", 88, 8)
	add("drive_window", 84, 8)
	-- Corredor de pedestres da rua até a entrada, e calçada da fachada.
	for x = 50, 54, 2 do
		for _, z in { 3, 5, 7, 9, 11, 16, 18 } do
			add("floor_sidewalk", x, z)
		end
	end
	for _, x in { 32, 36, 40, 44, 56, 60, 64, 68 } do
		add("floor_slab", x, 16)
	end
	for _, z in { 3, 10, 16 } do
		add("lantern_post", 50, z)
		add("lantern_post", 56 - 1, z)
	end
	-- Posto no canto da frente: duas baias com entrada pela rua da frente, uma
	-- bomba no fundo de cada uma e o tanque atrás.
	add("road_lot", 74, 3)
	for _, x in { 74, 77 } do
		add("road_3", x, 0)
		add("fuel_bay", x, 3)
		add("gas_pump", x + 1, 8, 2)
	end
	add("fuel_tank", 74, 10)
	add("ethanol_tank", 74, 12)
	add("diesel_tank", 77, 12)
	add("fuel_canopy", 74, 3)
	add("price_totem", 79, 10, 2)
	add("convenience_sign", 76, 16, 2)
	add("palm_tree", 74, 14)
	add("brand_pylon", 78, 16)
	add("billboard", 74, 18)
	add("cart_corral", 77, 14, 1)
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
	-- A primeira coluna (x 34) só na fileira do fundo: as duas da frente
	-- dariam lugar ao corredor do depósito (QA de tela f3213f5: estoquista
	-- sem caminho até o porta-paletes encostado na gôndola).
	-- Teste de 30 min: todas viradas para o fundo, de quem entrava só se via
	-- o verso. Agora os corredores 28-29 e 34-37 têm gôndolas dos dois lados
	-- (fileira 30 virada para a frente); o 31-32 fica de serviço.
	for _, z in { 27, 30, 33 } do
		for _, x in { 34, 37, 41, 44 } do
			if x ~= 34 or z == 33 then
				add("shelf_wide", x, z, if z == 30 then 2 else 0)
			end
		end
	end
	-- Geladeiras no fundo, viradas para a loja.
	add("fridge", 34, 38, 2)
	add("fridge_drinks", 37, 38, 2)
	add("fridge_dairy", 40, 38, 2)
	add("fridge_drinks", 43, 38, 2)
	add("fridge", 46, 38, 2)
	-- Depósito junto à doca.
	-- Encostados na parede, de frente para o corredor x 34-36 (giro 3 = +X).
	add("pallet_rack", 33, 27, 3)
	add("pallet_rack", 33, 30, 3)
	add("pallet", 48, 35)
	add("pallet", 48, 36)
	-- Forro com luminárias sobre o supermercado (quadros MC/MD: laje escura
	-- com sobras pretas e pouca luz).
	for x = BX0, 44, 4 do
		for z = BZ0, 36, 4 do
			add("ceiling_grid_light", x, z)
		end
	end

	-- ----------------------------------------------------------- átrio
	-- Portas viradas para o átrio (frente do item = +Z; r = 2 vira para -Z).
	add("elevator", 51, 37, 2)
	add("elevator", 55, 37, 2)
	-- Encostado na parede da entrada (no quadro ME tapava o átrio).
	add("directory_totem", 50, 21)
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
	-- Virados para dentro do banco (giro 1 ficava de frente para a parede).
	add("atm", 58, 31, 3)
	add("atm", 58, 32, 3)
	add("queue_stanchion", 61, 35)
	add("queue_stanchion", 63, 35)
	add("bench", 61, 31)
	add("plant", 66, 34)
	add("ceiling_light", 62, 34)

	-- ----------------------------------------------------------- praça
	add("fountain", 72, 28)
	-- Enfeites animados (cena 10 do Modo de teste).
	add("mini_carousel", 77, 36)
	add("pinwheel_garden", 70, 26)
	add("pinwheel_garden", 75, 26)
	add("mini_windmill", 78, 32)
	add("windsock_pole", 69, 37)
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
	add("road_barrier", 26, 39)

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

	-- ============================================ parte 2: 2º piso e fachada
	local F1 = 1
	-- Átrio no 2º piso: galeria em volta do vão (x 51..56, z 26..33).
	for x = 50, 56, 2 do
		for z = 20, 24, 2 do
			add("floor_porcelain", x, z, 0, F1)
		end
		add("floor_porcelain", x, 34, 0, F1)
	end
	for _, x in { 50, 57 } do
		for z = 26, 33 do
			add("floor_tile", x, z, 0, F1)
		end
	end
	-- Fundos do átrio: piso em volta dos poços dos elevadores (x 51-52 e 55-56, z 37-38).
	for x = 50, 57 do
		add("floor_tile", x, 36, 0, F1)
		add("floor_tile", x, 39, 0, F1)
		if x == 50 or x == 53 or x == 54 or x == 57 then
			add("floor_tile", x, 37, 0, F1)
			add("floor_tile", x, 38, 0, F1)
		end
	end
	-- Escada rolante do térreo, dentro do vão, chegando à galeria da frente.
	add("escalator", 53, 26, 0)
	-- Guarda-corpo de vidro em volta do vão (menos na chegada da escada rolante).
	for x = 51, 56 do
		if x ~= 53 and x ~= 54 then
			add("railing_glass", x, 25, 2, F1)
		end
		add("railing_glass", x, 34, 0, F1)
	end
	for z = 26, 33 do
		add("railing_glass", 50, z, 1, F1)
		add("railing_glass", 57, z, 3, F1)
	end

	-- Ala das lojas (x 32..49): corredor em z 28..31 até a galeria; 3 lojas
	-- na frente (z 20..27) e 3 nos fundos (z 32..39), de 6 células cada.
	local SHOPS = { 32, 38, 44 }
	for _, x0 in SHOPS do
		-- Vitrine + porta dupla + vidro para o corredor.
		add("wall_shopfront_wide", x0, 27, 2, F1)
		add("wall_door_double", x0 + 3, 27, 2, F1)
		add("wall_glass", x0 + 5, 27, 2, F1)
		add("wall_shopfront_wide", x0, 32, 0, F1)
		add("wall_door_double", x0 + 3, 32, 0, F1)
		add("wall_glass", x0 + 5, 32, 0, F1)
		-- Divisória com a loja do lado.
		if x0 + 5 < MARKET_X1 then
			for _, z in { 20, 21, 22, 23, 24, 25, 26, 27, 32, 33, 34, 35, 36, 37, 38, 39 } do
				add("wall_plaster", x0 + 5, z, 1, F1)
			end
		end
	end
	-- Ala das lojas | átrio: parede nas lojas, corredor aberto.
	for z = BZ0, BZ1 do
		if z < 28 or z > 31 then
			add("wall_plaster", MARKET_X1, z, 1, F1)
		end
	end
	-- Ala da direita (praça de alimentação, parte 3): parede com o mesmo
	-- corredor aberto da ala das lojas.
	for z = BZ0, BZ1 do
		if z < 28 or z > 31 then
			add("wall_plaster", ATRIUM_X1, z, 1, F1)
		end
	end
	-- Fachada do 2º piso: pele de vidro alta; fundos e laterais em tijolo.
	for x = BX0, BX1 do
		add("wall_window_tall", x, BZ0, 0, F1)
		add("wall_brick", x, BZ1, 2, F1)
	end
	for z = BZ0, BZ1 do
		add("wall_brick", BX0, z, 3, F1)
		add(if z <= CAFE_Z1 then "wall_window_tall" else "wall_brick", BX1, z, 1, F1)
	end
	-- Corredor: luminárias de teto vêm na laje do 3º piso (parte 3); por ora
	-- bancos e plantas.
	add("bench", 36, 29, 0, F1)
	add("plant_big", 42, 30, 0, F1)
	add("bench", 45, 29, 0, F1)
	add("plant_big", 33, 30, 0, F1)

	-- Lojas (frente: moda, joalheria, eletrônicos; fundos: sorveteria, açaí,
	-- departamentos), viradas para o corredor.
	-- Moda (x 32..37, z 20..27).
	add("clothes_rack", 33, 25, 2, F1)
	add("clothes_rack", 33, 22, 2, F1)
	add("shoe_shelf", 35, 21, 2, F1)
	-- Lado a lado, de frente para a loja (antes um tapava a porta do outro).
	add("fitting_room", 35, 24, 0, F1)
	add("fitting_room", 36, 24, 0, F1)
	-- Joalheria (x 38..43).
	add("jewel_case", 39, 25, 2, F1)
	add("jewel_case", 41, 25, 2, F1)
	add("jewel_case", 39, 22, 2, F1)
	add("jewel_case", 41, 22, 2, F1)
	-- Eletrônicos (x 44..49).
	add("demo_table", 45, 25, 2, F1)
	add("demo_table", 45, 22, 2, F1)
	add("shelf", 47, 21, 2, F1)
	-- Sorveteria (x 32..37, z 32..39).
	add("icecream_freezer", 33, 35, 0, F1)
	add("icecream_freezer", 35, 38, 2, F1)
	add("bistro_set", 33, 37, 0, F1)
	-- Açaí (x 38..43).
	add("acai_station", 39, 38, 2, F1)
	add("acai_station", 41, 38, 2, F1)
	add("bistro_set", 40, 35, 0, F1)
	-- Departamentos (x 44..49).
	add("shelf_wide", 45, 34, 0, F1)
	add("clothes_rack", 45, 38, 2, F1)
	add("shoe_shelf", 48, 36, 1, F1)
	-- Vitrines preenchidas (rodada 15:40, acabamento): manequins na moda e
	-- bustos com joias na joalheria, virados para o corredor, fora da faixa
	-- da porta e dos provadores.
	-- (Teste de 30 min: os de (32,26), (34,26) e (38,26) fechavam a passagem
	-- até a arara e as vitrines; ficam só nos cantos.)
	add("mannequin", 37, 26, 0, F1)
	add("bust_statue", 40, 26, 0, F1)
	-- Letreiros das lojas acima das vitrines, do lado do corredor.
	add("neon_sign", 33, 28, 0, F1)
	add("neon_sign", 39, 28, 0, F1)
	add("neon_sign", 45, 28, 0, F1)

	-- Segundo piso do estacionamento: laje sobre a rua lateral (x 20..31,
	-- z 4..39), com 9 vagas. Chega-se de carro pela rampa e a pé pela escada.
	for z = 4, 34, 6 do
		add("asphalt_dark_6", 26, z, 0, F1)
	end
	add("asphalt_dark_lot", 20, 4, 0, F1)
	add("asphalt_dark_3", 20, 9, 0, F1)
	for z = 12, 15 do
		add("asphalt_dark_1", 22, z, 0, F1)
	end
	add("asphalt_dark_3", 20, 16, 0, F1)
	for z = 19, 29, 5 do
		add("asphalt_dark_lot", 20, z, 0, F1)
	end
	add("asphalt_dark_6", 20, 34, 0, F1)
	add("ramp_straight", 23, 9, 0)
	add("stairs", 20, 12, 0)
	for z = 20, 29, 3 do
		add("parking_spot", 21, z, 1, F1)
	end
	for x = 20, 29, 3 do
		add("parking_spot", x, 35, 0, F1)
	end
	add("parking_spot", 29, 4, 2, F1)
	-- Colunas fora da pista e guarda-corpo em toda beirada.
	for _, z in { 4, 22, 30, 39 } do
		add("column_square", 20, z)
	end
	for _, z in { 4, 16, 28, 39 } do
		add("column_square", 31, z)
	end
	-- Mureta de 3 em 3 células; o resto do trecho em guarda-corpo simples.
	local function guard(x: number, z: number, n: number, r: number)
		local dx, dz = if r % 2 == 0 then 1 else 0, if r % 2 == 0 then 0 else 1
		local k = 0
		while k < n do
			local wide = n - k >= 3
			add(if wide then "parking_parapet" else "railing_steel", x + dx * k, z + dz * k, r, F1)
			k += if wide then 3 else 1
		end
	end
	guard(20, 4, 8, 3)
	guard(20, 16, 24, 3)
	guard(31, 4, 16, 1)
	guard(20, 4, 12, 0)
	guard(20, 39, 12, 2)
	-- Em volta do vão da rampa e do vão da escada.
	guard(22, 9, 10, 1)
	guard(26, 9, 10, 3)
	guard(23, 19, 3, 0)
	guard(22, 12, 4, 3)
	guard(20, 16, 2, 0)
	add("lantern_post", 20, 19, 0, F1)

	-- Sinalização: faixas no corredor de pedestres, lombadas antes dele na
	-- rua interna, mão direita na rua lateral e cancela no pé da rampa.
	for _, z in { 0, 13 } do
		add("crosswalk", 50, z)
		add("crosswalk", 53, z)
	end
	add("speed_bump", 48, 13, 1)
	add("speed_bump", 57, 13, 1)
	for _, z in { 7, 24 } do
		add("road_arrow", 27, z, 2)
		add("road_arrow", 30, z, 0)
	end
	add("parking_gate", 23, 19, 0)
	add("convex_mirror", 22, 17, 2)
	-- Totem de pagamento no corredor de pedestres, entre as vagas e a porta.
	add("parking_kiosk", 50, 8, 3)
	add("parking_sign", 20, 20)
	add("parking_sign", 55, 5)
	add("exit_sign", 20, 9, 0, F1)
	-- Luz embaixo da laje: uma fila sobre a rua lateral e outra sobre as vagas.
	for _, z in { 5, 13, 21, 29, 36 } do
		add("garage_light", 28, z)
	end
	for _, z in { 4, 22, 28, 34 } do
		add("garage_light", 23, z)
	end

	-- Cobertura (laje do 3º piso, por ora o teto do 2º) com o letreiro da
	-- marca. Os poços dos elevadores (x 51-52 e 55-56, z 37-38) ficam livres.
	-- Vão da escada do 2º para o 3º piso (x 52..55, z 22..23).
	for x = BX0, 64, 4 do
		for z = BZ0, BZ1, 4 do
			if (z ~= 36 or (x ~= 48 and x ~= 52 and x ~= 56)) and (x ~= 52 or z ~= 20) then
				add("floor_slab", x, z, 0, 2)
			end
		end
	end
	add("floor_porcelain", 52, 20, 0, 2)
	add("floor_porcelain", 54, 20, 0, 2)
	for _, x in { 48, 58 } do
		add("floor_porcelain", x, 36, 0, 2)
		add("floor_porcelain", x, 38, 0, 2)
	end
	for x = 50, 57 do
		add("floor_tile", x, 36, 0, 2)
		add("floor_tile", x, 39, 0, 2)
		if x == 50 or x == 53 or x == 54 or x == 57 then
			add("floor_tile", x, 37, 0, 2)
			add("floor_tile", x, 38, 0, 2)
		end
	end

	-- Entrada com presença: marquise sobre a porta do átrio, apoiada em
	-- colunas, com o letreiro grande da marca em cima e luz de fachada.
	for x = 50, 56, 2 do
		add("floor_porcelain", x, 18, 0, F1)
	end
	add("column_round", 50, 18)
	add("column_round", 57, 18)
	add("brand_fascia", 52, 18, 0, F1)
	add("brand_fascia", 50, 20, 0, 2)
	add("brand_fascia", 54, 20, 0, 2)
	for _, x in { 33, 36, 43, 46, 58, 67 } do
		add("ground_spot", x, 19)
	end
	add("hedge", 44, 19)
	add("hedge", 47, 18)
	add("flower_bed", 60, 18)
	add("palm_tree", 32, 19)
	add("palm_tree", 67, 18)
	add("flag_pole", 58, 18)
	add("flag_pole", 65, 18)

	-- ==================== parte 3: praça de alimentação, 3º e 4º pisos
	-- Praça de alimentação (2º piso, ala da direita x 58..66): três estações
	-- no fundo (lanches, açaí, sorvete), mesas no meio e a vista da avenida
	-- pela pele de vidro. As mesas ("table") são as primeiras do shopping, então
	-- quem compra lanche para comer senta aqui antes de subir ao restaurante.
	add("griddle", 59, 38, 2, F1)
	add("acai_station", 62, 38, 2, F1)
	add("icecream_freezer", 65, 38, 2, F1)
	add("menu_lightbox", 58, 39, 2, F1)
	add("menu_lightbox", 64, 39, 2, F1)
	-- Teste de tela adf62c0: de cima só se viam as mesas. Duas cadeiras de
	-- cada lado, viradas para a mesa (a mesa ocupa 2×2 células).
	local function seats(x: number, z: number, f: number)
		for dz = 0, 1 do
			add("chair", x - 1, z + dz, 3, f)
			add("chair", x + 2, z + dz, 1, f)
		end
	end
	for _, spot in { { 59, 22 }, { 63, 22 }, { 59, 25 }, { 63, 25 }, { 59, 32 }, { 63, 32 } } do
		add("table", spot[1], spot[2], 0, F1)
		seats(spot[1], spot[2], F1)
	end
	add("trash_bin", 66, 28, 0, F1)
	add("trash_bin", 58, 35, 0, F1)
	add("plant_big", 66, 21, 0, F1)
	add("plant_big", 66, 33, 0, F1)
	add("store_sign_food", 61, 28, 0, F1)

	-- 3º piso (f = 2, piso já posto como laje): saguão dos elevadores no
	-- meio, restaurante à esquerda e cinema à direita.
	local F2, F3 = 2, 3
	-- Escadas no saguão, uma em cima da outra deslocada (sobem para +X): do
	-- 2º ao 3º piso, do 3º ao 4º e (depois da laje do 4º) do 4º ao terraço. Sem elas o andar só
	-- teria elevador, e cliente e funcionário não chegariam (regra de acesso).
	add("stairs", 52, 22, 1, F1)
	add("stairs", 52, 26, 1, F2)
	-- Pele de vidro na frente e no fundo (peças de 3 células), tijolo nas laterais.
	for x = BX0, BX1 - 2, 3 do
		add("wall_window_triple", x, BZ0, 0, F2)
		add("wall_window_triple", x, BZ1, 2, F2)
	end
	for z = BZ0, BZ1 - 2, 3 do
		add("wall_window_triple", BX0, z, 3, F2)
		add("wall_window_triple", BX1, z, 1, F2)
	end
	add("wall_glass", BX0, BZ1, 3, F2)
	add("wall_glass", BX1, BZ1, 1, F2)
	-- Vidro (peças de 3 células) com porta dupla em frente aos elevadores.
	local function glassDoor(x: number, f: number)
		for _, z in { 20, 23, 26, 32, 35 } do
			add("wall_window_triple", x, z, 1, f)
		end
		for _, z in { 29, 38, 39 } do
			add("wall_glass", x, z, 1, f)
		end
		add("wall_door_double", x, 30, 1, f)
	end
	-- Restaurante | saguão.
	glassDoor(MARKET_X1, F2)
	-- Saguão | cinema: parede cheia com uma porta dupla.
	for z = BZ0, BZ1 do
		if z ~= 30 and z ~= 31 then
			add("wall_plaster", ATRIUM_X1, z, 1, F2)
		end
	end
	add("wall_door_double", ATRIUM_X1, 30, 1, F2)
	-- Saguão: bilheteria, pipoca, tapete vermelho, placas e bancos.
	add("ticket_booth", 56, 32, 1, F2)
	add("popcorn_cart", 57, 29, 0, F2)
	add("store_sign_cinema", 54, 34, 2, F2)
	add("store_sign_food", 51, 34, 2, F2)
	add("plant_big", 50, 24, 0, F2)
	add("plant_big", 57, 24, 0, F2)
	add("wayfinding_pylon", 50, 21, 0, F2)
	-- Restaurante (x 32..49): 12 mesas em três fileiras, cozinha aberta no
	-- fundo da esquerda, adega e recepção perto da porta.
	for _, x in { 34, 38, 42, 46 } do
		for _, z in { 21, 25, 29 } do
			add("table", x, z, 0, F2)
			seats(x, z, F2)
		end
	end
	add("pizza_oven", 33, 37, 2, F2)
	add("pizza_oven", 36, 37, 2, F2)
	add("spice_jars_shelf", 38, 38, 2, F2)
	add("juice_dispenser", 39, 38, 2, F2)
	-- Cozinha de inox (peças da leva 1 de equipamentos): coifas sobre os
	-- fornos, bancada de preparo, pia e lava-louças.
	add("range_hood", 33, 38, 2, F2)
	add("range_hood", 36, 38, 2, F2)
	add("prep_table_steel", 34, 35, 2, F2)
	add("sink_industrial", 41, 38, 2, F2)
	add("dishwasher_industrial", 43, 38, 2, F2)
	add("wine_rack", 47, 38, 2, F2)
	add("wine_rack", 48, 38, 2, F2)
	add("menu_easel", 48, 32, 3, F2)
	add("plant_big", 48, 20, 0, F2)
	-- Restaurante vendendo: forno, bufê e fritadeira de frente para o salão e
	-- caixa próprio no canto (quem come aqui paga aqui; ShopLogic.laneFloors).
	add("counter", 32, 33, 2, F2)
	add("counter", 44, 33, 2, F2)
	add("oven_industrial", 35, 33, 2, F2)
	add("buffet_counter", 38, 33, 2, F2)
	add("fryer", 42, 33, 2, F2)
	add("kitchen_line", 38, 36, 2, F2)
	-- Padaria: duas estantes para os pães (com uma vitrine só, no café do térreo,
	-- o padeiro não se pagava) e um porta-paletes para a cozinha não depender
	-- do depósito do térreo.
	add("bread_rack", 46, 33, 2, F2)
	add("bread_rack", 32, 27, 3, F2)
	add("pallet_rack", 44, 36, 2, F2)
	add("plant_big", 48, 36, 0, F2)
	-- Cinema (x 58..66): tela no fundo e 6 fileiras (2 blocos de 6 lugares
	-- por fileira, corredor no meio) viradas para ela.
	add("cinema_screen", 60, 39, 2, F2)
	for k = 0, 5 do
		local z = 24 + k * 2
		add("cinema_seats", 58, z, 2, F2)
		add("cinema_seats", 63, z, 2, F2)
	end

	-- 4º piso (f = 3): laje com os poços dos elevadores livres, academia à
	-- esquerda e escritório à direita.
	-- Vão da escada do 3º para o 4º piso (x 52..55, z 26..27).
	for x = BX0, 64, 4 do
		for z = BZ0, BZ1, 4 do
			if (z ~= 36 or (x ~= 48 and x ~= 52 and x ~= 56)) and (x ~= 52 or z ~= 24) then
				add("floor_slab", x, z, 0, F3)
			end
		end
	end
	add("floor_porcelain", 52, 24, 0, F3)
	add("floor_porcelain", 54, 24, 0, F3)
	add("stairs", 52, 30, 1, F3)
	for _, x in { 48, 58 } do
		add("floor_porcelain", x, 36, 0, F3)
		add("floor_porcelain", x, 38, 0, F3)
	end
	for x = 50, 57 do
		add("floor_tile", x, 36, 0, F3)
		add("floor_tile", x, 39, 0, F3)
		if x == 50 or x == 53 or x == 54 or x == 57 then
			add("floor_tile", x, 37, 0, F3)
			add("floor_tile", x, 38, 0, F3)
		end
	end
	for x = BX0, BX1 - 2, 3 do
		add("wall_window_triple", x, BZ0, 0, F3)
		add("wall_window_triple", x, BZ1, 2, F3)
	end
	for z = BZ0, BZ1 - 2, 3 do
		add("wall_window_triple", BX0, z, 3, F3)
		add("wall_window_triple", BX1, z, 1, F3)
	end
	add("wall_glass", BX0, BZ1, 3, F3)
	add("wall_glass", BX1, BZ1, 1, F3)
	-- Academia | saguão e saguão | escritório: vidro com porta dupla.
	glassDoor(MARKET_X1, F3)
	glassDoor(ATRIUM_X1, F3)
	add("store_sign_gym", 51, 34, 2, F3)
	add("bench", 53, 22, 0, F3)
	add("plant_big", 50, 20, 0, F3)
	add("plant_big", 57, 20, 0, F3)
	-- Academia (x 32..49): esteiras e bicicletas de frente para o vidro da
	-- avenida, supinos no meio, armários perto da porta.
	for x = 33, 45, 3 do
		add("treadmill", x, 21, 2, F3)
	end
	for x = 34, 46, 4 do
		add("exercise_bike", x, 25, 2, F3)
	end
	for x = 35, 44, 3 do
		add("weight_bench", x, 31, 0, F3)
	end
	add("locker_bank", 46, 38, 2, F3)
	add("locker_bank", 43, 38, 2, F3)
	add("water_cooler", 48, 36, 3, F3)
	add("corner_mirror", 32, 36, 1, F3)
	-- Escritório da empresa (x 58..66): recepção, mesas em ilha, sala de
	-- reunião de fundo com quadro branco.
	add("reception_desk_small", 60, 30, 1, F3)
	for _, x in { 59, 63 } do
		for _, z in { 21, 24 } do
			add("l_desk_top", x, z, 0, F3)
			add("office_chair", x, z + 1, 2, F3)
		end
	end
	add("communal_table", 62, 35, 0, F3)
	add("whiteboard", 62, 39, 2, F3)
	add("file_cabinet", 66, 27, 3, F3)
	add("bookcase_tall", 66, 28, 3, F3)
	add("printer_station", 66, 33, 3, F3)
	add("sofa_three", 63, 29, 2, F3)
	add("plant_big", 58, 38, 0, F3)

	-- Cobertura (f = 4): laje com terraço, pergolado, varal de luzes e
	-- jardim; os poços dos elevadores ficam livres.
	local F4 = 4
	-- Vão da escada do 4º piso para o terraço (x 52..55, z 30..31).
	for x = BX0, 64, 4 do
		for z = BZ0, BZ1, 4 do
			if (z ~= 36 or (x ~= 48 and x ~= 52 and x ~= 56)) and (x ~= 52 or z ~= 28) then
				add("floor_slab", x, z, 0, F4)
			end
		end
	end
	add("floor_porcelain", 52, 28, 0, F4)
	add("floor_porcelain", 54, 28, 0, F4)
	for x = 50, 57 do
		add("floor_tile", x, 36, 0, F4)
		add("floor_tile", x, 39, 0, F4)
		if x == 50 or x == 53 or x == 54 or x == 57 then
			add("floor_tile", x, 37, 0, F4)
			add("floor_tile", x, 38, 0, F4)
		end
	end
	for _, x in { 48, 58 } do
		add("floor_porcelain", x, 36, 0, F4)
		add("floor_porcelain", x, 38, 0, F4)
	end
	add("pergola", 44, 33, 0, F4)
	add("pergola", 60, 33, 0, F4)
	for _, x in { 44, 48, 58, 62 } do
		add("string_lights", x, 26, 0, F4)
	end
	for _, x in { 36, 40, 60, 64 } do
		add("planter_box", x, 22, 0, F4)
	end
	add("garden_seat", 45, 30, 0, F4)
	add("garden_seat", 60, 30, 0, F4)
	add("brand_fascia", 52, 20, 0, F4)
	-- Terraço ocupado (quadro MM, adf62c0: só um banco e as luzes): mesas de
	-- bistrô, espreguiçadeiras, árvores em vaso, fogo de chão, churrasqueira e
	-- guarda-corpo de vidro em toda a borda da cobertura.
	for _, spot in { { 34, 27 }, { 38, 27 }, { 34, 30 }, { 38, 30 }, { 63, 27 }, { 63, 30 } } do
		add("bistro_set", spot[1], spot[2], 0, F4)
	end
	for _, x in { 33, 35, 37, 39, 64, 66 } do
		add("sun_lounger", x, 35, 0, F4)
	end
	for _, spot in { { 32, 20 }, { 32, 38 }, { 46, 38 }, { 58, 20 }, { 66, 38 } } do
		add("potted_tree", spot[1], spot[2], 0, F4)
	end
	add("fire_pit", 41, 31, 0, F4)
	add("patio_heater", 40, 28, 0, F4)
	add("patio_heater", 62, 33, 0, F4)
	add("picnic_table", 41, 36, 0, F4)
	add("bbq_grill", 44, 37, 0, F4)
	for _, x in { 44, 48, 56 } do
		add("flower_bed", x, 22, 0, F4)
	end
	for x = BX0, BX1 do
		add("railing_glass", x, BZ0, 0, F4)
		add("railing_glass", x, BZ1, 2, F4)
	end
	for z = BZ0, BZ1 do
		add("railing_glass", BX0, z, 3, F4)
		add("railing_glass", BX1, z, 1, F4)
	end

	return list
end

return DemoMall
