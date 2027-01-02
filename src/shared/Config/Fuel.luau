--!strict
--[[
	Fuel: posto de combustível (diretriz de 2027-01-01, seção 5), ciclo básico.
	Regras em Logic/FuelLogic, mundo e dinheiro em FuelService. A baia fica em
	Infra.BAYS: o carro chega pela mesma malha de ruas das vagas.

	Um tipo só de combustível por enquanto: gasolina comum, com preço tabelado.
]]

local Fuel = {}

Fuel.BUSINESS = "fuel"

Fuel.PUMPS = table.freeze({ gas_pump = true }) :: { [string]: boolean }
Fuel.TANKS = table.freeze({ fuel_tank = 1000 }) :: { [string]: number } -- litros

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

-- Peças que o aparelho acompanha: atributos FuelAt, FuelDur e FuelLiters.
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
