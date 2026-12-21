--!strict
--[[
	Vehicles: veículos de carga (V0.3b). Ver docs/V0.3_PLAN.md e GDD,
	"Logística física".

	Picape: o jogador chama na rua do próprio terreno, dirige até o centro de
	distribuição, compra caixas pelo PREÇO DE TABELA (sem os +15% da entrega)
	e leva até a doca da loja. A carga fica salva no perfil (shop.cargo): sair
	do jogo não faz perder mercadoria paga.

	Todos os números ficam aqui para ajustar sem mexer em código.
]]

export type Vehicle = {
	id: string,
	capacity: number, -- caixas na caçamba
	maxSpeed: number, -- studs/s
	reverseSpeed: number,
	accel: number, -- studs/s²
	turnRate: number, -- rad/s em velocidade máxima
	size: { w: number, l: number, h: number },
}

local Vehicles = {}

Vehicles.PICKUP = {
	id = "pickup",
	capacity = 12,
	maxSpeed = 60,
	reverseSpeed = 20,
	accel = 30,
	turnRate = 1.6,
	size = { w = 6.5, l = 14, h = 6 }, -- igual a Dimensions.VEHICLE_PICKUP
} :: Vehicle

-- Ponto de carga do centro de distribuição (pátio na frente das docas).
-- Igual ao prédio "distribution" de Config/City (x 1360, frente em z 1410).
Vehicles.LOADING = { x = 1360, z = 1395, radius = 60 }
-- Distância máxima entre a picape e uma doca da loja para descarregar.
Vehicles.UNLOAD_RADIUS = 40
-- Distância máxima entre o jogador e a picape para carregar/descarregar a pé.
Vehicles.PLAYER_RADIUS = 40
-- Espera mínima entre dois chamados da picape (evita spam de peças).
Vehicles.CALL_COOLDOWN = 5

return Vehicles
