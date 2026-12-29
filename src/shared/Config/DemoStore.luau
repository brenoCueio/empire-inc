--!strict
--[[
	DemoStore: supermercado de demonstração (só DEV/TESTE, comando "buildDemo").

	Serve de régua para validar escala, circulação e mecânicas no Studio:
	estacionamento, fachada de vidro com porta dupla, caixas, gôndolas,
	geladeiras, depósito com porta-paletes, doca de carga lateral com pista
	para caminhão vinda da rua, escada e mezanino (2º andar) com escritório.

	Coordenadas locais do território (célula 4 studs; z = 0 encosta na rua).
	Usa as parcelas 2,0 (frente) e 2,1 e o 2º andar. Módulo PURO.
]]

local DemoStore = {}

export type Entry = { i: string, x: number, z: number, f: number, r: number }

DemoStore.PARCELS = { "2,0", "2,1" }
DemoStore.FLOORS = 2

-- Prédio: x 42..53 (12 células = 48 studs), z 6..25 (20 células = 80 studs).
local X0, X1, Z0, Z1 = 42, 53, 6, 25

function DemoStore.entries(): { Entry }
	local list: { Entry } = {}
	local function add(i: string, x: number, z: number, f: number, r: number)
		table.insert(list, { i = i, x = x, z = z, f = f, r = r })
	end

	-- Piso do térreo: lajes 4×4 (mármore na frente, concreto no resto).
	for x = X0, X1, 4 do
		for z = Z0, Z1, 4 do
			add(if z == Z0 then "floor_marble_big" else "floor_slab", x, z, 0, 0)
		end
	end

	-- Estacionamento na frente (2 vagas) e plantas na entrada.
	-- Entram direto da rampa do meio-fio (o asfalto dela serve de manobra).
	add("road_6", 47, 0, 0, 0)
	add("parking_spot", 47, 0, 0, 0)
	add("parking_spot", 50, 0, 0, 0)
	add("plant_big", 46, 5, 0, 0)
	add("plant_big", 49, 5, 0, 0)

	-- Fachada (borda da frente): vidro e porta dupla no meio.
	for x = X0, X1 do
		if x == 47 then
			add("wall_door_double", 47, Z0, 0, 0)
		elseif x ~= 48 then
			add("wall_glass", x, Z0, 0, 0)
		end
	end
	-- Fundos
	for x = X0, X1 do
		add("wall", x, Z1, 0, 2)
	end
	-- Lateral esquerda
	for z = Z0, Z1 do
		add("wall", X0, z, 0, 3)
	end
	-- Lateral direita (tijolo) com a porta de doca de aço (3 células).
	for z = Z0, Z1 do
		if z == 18 then
			add("dock_door", X1, 18, 0, 1)
		elseif z < 18 or z > 20 then
			add("wall_brick", X1, z, 0, 1)
		end
	end

	-- Caixas perto da entrada.
	add("checkout", 43, 9, 0, 0)
	add("checkout", 43, 12, 0, 0)
	add("basket_stack", 46, 7, 0, 0)
	-- Gôndolas em corredores.
	for _, z in { 15, 18, 21 } do
		add("shelf_wide", 43, z, 0, 0)
		add("shelf_wide", 47, z, 0, 0)
	end
	-- Geladeiras no fundo, viradas para a loja.
	add("fridge", 43, 24, 0, 2)
	add("fridge", 46, 24, 0, 2)
	-- Depósito junto à doca.
	add("pallet_rack", 49, 24, 0, 2)
	add("pallet", 51, 21, 0, 0)
	add("pallet", 51, 22, 0, 0)

	-- Escada até o mezanino (sobe em direção à rua) e o 2º andar.
	add("stairs", 51, 8, 0, 0)
	-- Mezanino: x 42..50, z 6..13; mais o patamar da escada (x 51..52, z 6..7).
	for x = 42, 50 do
		for z = 6, 13 do
			add("floor_wood", x, z, 1, 0)
		end
	end
	for x = 51, 52 do
		for z = 6, 7 do
			add("floor_wood", x, z, 1, 0)
		end
	end
	-- Guarda-corpo do mezanino (borda dos fundos e lateral da escada).
	for x = 42, 50 do
		add("half_wall", x, 13, 1, 2)
	end
	for z = 8, 13 do
		add("half_wall", 50, z, 1, 1)
	end
	-- Bordas que dão para a rua, para a lateral e para o vão ao lado do patamar.
	for x = 42, 52 do
		add("half_wall", x, 6, 1, 0)
	end
	for z = 6, 13 do
		add("half_wall", 42, z, 1, 3)
	end
	for z = 6, 7 do
		add("half_wall", 52, z, 1, 1)
	end
	-- Escritório no mezanino.
	add("desk", 43, 7, 1, 0)
	add("chair", 44, 8, 1, 2)
	add("plant", 42, 6, 1, 0)
	add("lamp", 49, 6, 1, 0)

	return list
end

return DemoStore
