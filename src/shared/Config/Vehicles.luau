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
	price: number?, -- compra para a frota (nil = já vem com o jogo)
	unlockLevel: number?,
	paint: { number }?, -- RGB da carroceria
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

-- Frota (fila 23): o jogador compra veículos maiores e escolhe qual chamar.
-- Mais caixas por viagem, mas mais lento e mais difícil de manobrar.
Vehicles.VAN = {
	id = "van",
	capacity = 24,
	maxSpeed = 50,
	reverseSpeed = 16,
	accel = 22,
	turnRate = 1.3,
	size = { w = 7, l = 17, h = 8 },
	price = 45_000,
	unlockLevel = 5,
	paint = { 236, 236, 230 },
} :: Vehicle

Vehicles.TRUCK = {
	id = "truck",
	capacity = 40,
	maxSpeed = 42,
	reverseSpeed = 12,
	accel = 16,
	turnRate = 1.0,
	size = { w = 8, l = 22, h = 10 },
	price = 140_000,
	unlockLevel = 10,
	paint = { 196, 64, 52 },
} :: Vehicle

Vehicles.FLEET = table.freeze({ Vehicles.PICKUP, Vehicles.VAN, Vehicles.TRUCK }) :: { Vehicle }
Vehicles.MAX_CAPACITY = Vehicles.TRUCK.capacity

function Vehicles.get(id: any): Vehicle?
	for _, v in Vehicles.FLEET do
		if v.id == id then
			return v
		end
	end
	return nil
end

-- Ponto de carga do centro de distribuição (pátio na frente das docas).
-- Igual ao prédio "distribution" de Config/City (x 1360, frente em z 1410).
Vehicles.LOADING = { x = 1360, z = 1395, radius = 60 }
-- Distância máxima entre a picape e uma doca da loja para descarregar.
Vehicles.UNLOAD_RADIUS = 40
-- Distância máxima entre o jogador e a picape para carregar/descarregar a pé.
Vehicles.PLAYER_RADIUS = 40
-- Espera mínima entre dois chamados da picape (evita spam de peças).
Vehicles.CALL_COOLDOWN = 5
-- Motorista contratado (fila 23): salário por minuto e a rota até o CD.
-- Picape ~110 s, van ~120 s, caminhão ~131 s por viagem (entrega do
-- fornecedor: 300 s e +15%).
Vehicles.DRIVER = table.freeze({ salary = 7, routeStuds = 3000, loadSeconds = 60 })

return Vehicles
