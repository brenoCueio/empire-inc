--!strict
--[[
	Fuel: posto de combustível (diretriz de 2027-01-01, seção 5), ciclo básico.
	Regras em Logic/FuelLogic, mundo e dinheiro em FuelService. A baia fica em
	Infra.BAYS: o carro chega pela mesma malha de ruas das vagas.

	Gasolina, etanol e diesel: preço tabelado e um tanque próprio para cada um.
	Na mesma baia, o equipamento encostado decide o serviço: bomba, carregador
	elétrico ou calibrador. A lavagem é uma baia própria. Números conferidos por
	simulação: docs/FUEL.md, tools/fuel_sim.luau.
]]

local Fuel = {}

Fuel.BUSINESS = "fuel"

Fuel.PUMPS = table.freeze({ gas_pump = true }) :: { [string]: boolean }
Fuel.TANKS = table.freeze({
	fuel_tank = 1000,
	ethanol_tank = 1000,
	diesel_tank = 1000,
}) :: { [string]: number } -- litros
Fuel.TANK_KIND = table.freeze({
	fuel_tank = "fuel",
	ethanol_tank = "ethanol",
	diesel_tank = "diesel",
}) :: { [string]: string }

-- $ por litro: venda e compra (fornecedor, já com a entrega).
Fuel.PRICE = 6
Fuel.COST = 5.4

-- Pedidos ao fornecedor, em litros, e o tempo até o caminhão-tanque chegar.
Fuel.ORDERS = table.freeze({ 250, 500, 1000 }) :: { number }
Fuel.DELIVERY_SECONDS = 120
Fuel.MAX_ORDERS = 3 -- caminhões a caminho ao mesmo tempo

-- Cada carro pede de MIN a MAX litros, na vazão FLOW (litros por segundo).
Fuel.MIN_LITERS, Fuel.MAX_LITERS = 10, 30
Fuel.FLOW = 2.5
Fuel.PAY_SECONDS = 2
Fuel.DRIVE_SECONDS = 8 -- só quando não há carro desenhado (teste)

-- Carros por minuto na primeira baia; cada baia a mais rende SAME da anterior.
Fuel.PULL = 1.1
Fuel.SAME = 0.8

-- Serviços sem combustível nem fornecedor. Cobram units × price; duram seconds
-- ou units / flow. pull: carros por minuto no primeiro equipamento do tipo.
export type Service = {
	min: number,
	max: number,
	price: number,
	pull: number,
	flow: number?,
	seconds: number?,
	hose: boolean?,
}
Fuel.SERVICES = table.freeze({
	ev = table.freeze({ min = 15, max = 35, price = 1, pull = 0.3, flow = 1, hose = true }),
	air = table.freeze({ min = 1, max = 1, price = 6, pull = 0.5, seconds = 12, hose = true }),
	wash = table.freeze({ min = 1, max = 1, price = 25, pull = 0.6, seconds = 18 }),
	vacuum = table.freeze({ min = 1, max = 1, price = 10, pull = 0.4, seconds = 25, hose = true }),
}) :: { [string]: Service }
Fuel.ORDER_KINDS =
	table.freeze({ "fuel", "ethanol", "diesel", "ev", "air", "wash", "vacuum" }) :: { string }
-- Equipamento encostado na baia -> serviço.
Fuel.EQUIPMENT = table.freeze({
	gas_pump = "fuel",
	ev_charger = "ev",
	air_pump = "air",
	car_vacuum = "vacuum",
}) :: {
	[string]: string,
}
-- Baias que já são o equipamento.
Fuel.SELF = table.freeze({ wash_bay = "wash" }) :: { [string]: string }

-- Frentista (Store.STAFF): mais motoristas preferem ser atendidos e a baia
-- libera antes (enche mais rápido e já cobra enquanto abastece). Só vale para o combustível.
Fuel.ROLE = "attendant"
Fuel.HELP_PULL = 1.5
Fuel.HELP_FLOW = 2

-- Óleo: com frentista, parte dos motoristas de combustível aceita uma unidade
-- deste produto, que sai do expositor da loja ao preço de tabela.
Fuel.OIL = "part_oil"
Fuel.OIL_CHANCE = 0.1

-- Gerente do posto (Store.STAFF): pede combustível quando o que há no tanque e
-- a caminho fica abaixo de LOW. Nunca deixa o saldo abaixo de RESERVE.
Fuel.MANAGER = "stationmanager"
Fuel.LOW = 0.35
Fuel.RESERVE = 1000

-- Atrativos, somados e valendo para o posto inteiro. A cobertura vale na
-- proporção das baias cobertas; o totem de preços, uma vez.
Fuel.CANOPIES = table.freeze({ fuel_canopy = true }) :: { [string]: boolean }
Fuel.SIGNS = table.freeze({ price_totem = true }) :: { [string]: boolean }
Fuel.CANOPY_LURE = 0.15
Fuel.SIGN_LURE = 0.1

-- Conveniência: com a placa, parte de quem abastece ou recarrega leva o carro
-- para uma vaga e entra na loja como cliente de compra rápida. Precisa da
-- empresa aberta, de vaga livre ligada à rua e de lugar na fila.
Fuel.STORE_SIGNS = table.freeze({ convenience_sign = true }) :: { [string]: boolean }
Fuel.VISIT_CHANCE = 0.35
Fuel.VISITORS = table.freeze({ fuel = true, ethanol = true, diesel = true, ev = true }) :: {
	[string]: boolean,
}

-- Combustíveis. "fuel" é a gasolina (nome antigo, está nos perfis salvos).
-- price e cost por litro; pull como o de Fuel.PULL. Todos usam as mesmas
-- baias e bombas, então disputam lugar quando o posto enche.
export type Type = { price: number, cost: number, min: number, max: number, pull: number }
Fuel.TYPES = table.freeze({
	fuel = table.freeze({
		price = Fuel.PRICE,
		cost = Fuel.COST,
		min = Fuel.MIN_LITERS,
		max = Fuel.MAX_LITERS,
		pull = Fuel.PULL,
	}),
	ethanol = table.freeze({ price = 4, cost = 3.5, min = 15, max = 35, pull = 0.3 }),
	diesel = table.freeze({ price = 7, cost = 6.2, min = 30, max = 60, pull = 0.2 }),
}) :: { [string]: Type }
Fuel.TYPE_ORDER = table.freeze({ "fuel", "ethanol", "diesel" }) :: { string }

-- Peças que o aparelho acompanha: atributos FuelAt, FuelDur, FuelLiters e
-- FuelKind.
Fuel.TAG = "EmpireFuelPump"

-- Caminhão-tanque do fornecedor: só um modelo no mundo, fora do catálogo.
Fuel.TRUCK = table.freeze({
	id = "tanker_truck",
	shape = "tankerTruck",
	w = 2,
	d = 6,
	h = 8,
	color = { 210, 40, 40 },
	material = "SmoothPlastic",
})
Fuel.UNLOAD_SECONDS = 8
Fuel.TRUCK_LEAD = 12 -- segundos antes da entrega em que ele aparece

return table.freeze(Fuel)
