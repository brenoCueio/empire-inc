--!nocheck
--[[
	Simula o posto com a regra de verdade (Logic/FuelLogic): lucro por minuto
	com movimento baixo, médio e alto, e o que o frentista, a cobertura e o
	totem de preços acrescentam. Uso: lune run tools/fuel_sim
]]
local Fuel = require("../src/shared/Config/Fuel")
local FuelLogic = require("../src/shared/Logic/FuelLogic")

local MINUTES = 600
local DRIVE = 11 -- segundos da rua à baia no shopping de teste
local MOVES = { 0.92, 1, 1.3, 2 } -- só estacionamento pago; normal; campanha; teto

local function play(count, boost: number, lure: number, attended: boolean, tanks, onSale): number
	local s = {
		bays = {},
		kinds = {},
		count = count,
		lure = lure,
		total = 0,
		capacity = 1000,
		tanks = tanks or { fuel = 1000 },
	}
	for kind, n in count do
		for k = 1, n do
			s.bays[kind .. k], s.kinds[kind .. k] = "pump", kind
		end
	end
	local x = 7919
	local function rng(): number
		x = (x * 16807) % 2147483647
		return x / 2147483647
	end
	local sim, saved = FuelLogic.newSim(), FuelLogic.new()
	for _ = 1, MINUTES * 60 do
		for kind in s.tanks do
			FuelLogic.tank(saved, kind, true).l = 1000
		end
		for _, e in FuelLogic.step(sim, saved, s, 1, rng, Fuel, boost, attended) do
			if e.kind == "arrive" then
				FuelLogic.setDrive(sim, e.id, DRIVE)
			elseif e.kind == "sale" and onSale then
				onSale()
			end
		end
	end
	local profit = saved.r - saved.c
	for _, c in saved.t or {} do
		profit += c.r - c.c
	end
	for _, c in saved.s or {} do
		profit += c.r
	end
	return profit / MINUTES
end

local function row(name: string, get: (number) -> number)
	local cells = { name }
	for _, boost in MOVES do
		table.insert(cells, string.format("$%.1f", get(boost)))
	end
	print("| " .. table.concat(cells, " | ") .. " |")
end
print("| Lucro por minuto | 92% | 100% | 130% | 200% |\n|---|---|---|---|---|")
for n = 1, 4 do
	row(`{n} baia(s) de gasolina`, function(b)
		return play({ fuel = n }, b, 1, false)
	end)
end
for _, kind in { "ev", "air", "wash", "vacuum" } do
	row(`1 {kind}`, function(b)
		return play({ [kind] = 1 }, b, 1, false)
	end)
end
print("\nO que cada melhoria acrescenta (frentista antes do salário)")
for n = 1, 4 do
	row(`frentista, {n} baia(s)`, function(b)
		return play({ fuel = n }, b, 1, true) - play({ fuel = n }, b, 1, false)
	end)
end
for n = 1, 4 do
	row(`cobertura, {n} baia(s)`, function(b)
		return play({ fuel = n }, b, 1 + Fuel.CANOPY_LURE, false) - play({ fuel = n }, b, 1, false)
	end)
	row(`totem, {n} baia(s)`, function(b)
		return play({ fuel = n }, b, 1 + Fuel.SIGN_LURE, false) - play({ fuel = n }, b, 1, false)
	end)
end

print("\nO que cada combustível a mais acrescenta a quem já vende gasolina")
local GAS = { fuel = 1000 }
for n = 1, 4 do
	for _, more in
		{
			{ "etanol", { fuel = 1, ethanol = 1 } },
			{ "diesel", { fuel = 1, diesel = 1 } },
			{ "os dois", { fuel = 1, ethanol = 1, diesel = 1 } },
		}
	do
		row(`{more[1]}, {n} baia(s)`, function(b)
			return play({ fuel = n }, b, 1, false, more[2]) - play({ fuel = n }, b, 1, false, GAS)
		end)
	end
	row(`frentista com os três, {n} baia(s)`, function(b)
		local all = { fuel = 1, ethanol = 1, diesel = 1 }
		return play({ fuel = n }, b, 1, true, all) - play({ fuel = n }, b, 1, false, all)
	end)
end

-- Conveniência: lucro a mais de uma loja pequena (três expositores sempre
-- cheios, um caixa) quando motoristas do posto entram para compra rápida.
local Products = require("../src/shared/Config/Products")
local Store = require("../src/shared/Config/Store")
local ShopLogic = require("../src/shared/Logic/ShopLogic")
local StockLogic = require("../src/shared/Logic/StockLogic")
local LAYOUT = {
	door = { i = "wall_door", x = 1, z = 0, r = 0, t = 1 },
	till = { i = "checkout", x = 2, z = 2, r = 0, t = 1 },
	s1 = { i = "shelf", x = 3, z = 3, r = 0, t = 1 },
	s2 = { i = "shelf_wide", x = 7, z = 3, r = 0, t = 1 },
	f1 = { i = "fridge", x = 10, z = 3, r = 0, t = 1 },
}
local ASSIGN = { s1 = "pasta", s2 = "cookies", f1 = "soda_can" }
local function store(boost: number, perMinute: number): (number, number)
	local shop = {
		stock = {},
		deliveries = {},
		lotSeq = 0,
		shelves = {},
		rating = { avg = 0, n = 0 },
		stats = { sales = 0, units = 0, customers = 0, lost = 0 },
		prices = {},
		xp = 0,
		level = 1,
	}
	shop.open = true
	for pid, id in ASSIGN do
		shop.shelves[pid] = { p = id, u = 1000 }
	end
	local x = 4242
	local function rng(): number
		x = (x * 16807) % 2147483647
		return x / 2147483647
	end
	local sim = ShopLogic.newSim()
	sim.boost = boost
	local profit, came, acc = 0, 0, 0
	for _ = 1, MINUTES * 120 do
		acc += perMinute / 120
		if acc >= 1 then
			acc -= 1
			came += if ShopLogic.guest(sim, shop, LAYOUT, Products, rng, Store) then 1 else 0
		end
		for _, e in ShopLogic.step(sim, shop, LAYOUT, 0.5, rng, Products, Store) do
			if e.kind == "sale" then
				profit += e.amount or 0
			end
		end
		for pid, id in ASSIGN do
			local sold = 1000 - shop.shelves[pid].u
			local p = Products.get(id)
			profit -= sold * StockLogic.orderCost(p, 1, Products) / p.unitsPerBox
			shop.shelves[pid].u = 1000
		end
	end
	return profit / MINUTES, came / MINUTES
end
print("\nO que a placa de conveniência acrescenta a uma loja pequena")
for n = 1, 4 do
	row(`{n} baia(s) de gasolina`, function(b)
		local cars = 0
		play({ fuel = n }, b, 1, false, nil, function()
			cars += 1
		end)
		local with = store(b, cars / MINUTES * Fuel.VISIT_CHANCE)
		local without = store(b, 0)
		return with - without
	end)
end

-- Gerente ($2/min): quem compra sem ele é o dono, que só olha o posto de tempos
-- em tempos e enche o tanque. Lucro já sem o salário do gerente.
local function supplied(n: number, boost: number, every: number?, attended: boolean): number
	local s = { bays = {}, kinds = {}, count = { fuel = n }, lure = 1, total = n }
	s.capacity, s.tanks = 1000, { fuel = 1000 }
	for k = 1, n do
		s.bays["b" .. k], s.kinds["b" .. k] = "pump", "fuel"
	end
	local x = 7919
	local function rng(): number
		x = (x * 16807) % 2147483647
		return x / 2147483647
	end
	local sim, saved = FuelLogic.newSim(), FuelLogic.new()
	saved.l = 1000
	for now = 1, MINUTES * 60 do
		FuelLogic.deliver(saved, now)
		if not every then
			local liters, kind = FuelLogic.restock(saved, s.tanks, 1e6, Fuel)
			if liters then
				FuelLogic.order(saved, liters, now, Fuel, kind)
			end
		elseif now % (every * 60) == 0 then
			for k = #Fuel.ORDERS, 1, -1 do
				while not FuelLogic.refuse(saved, Fuel.ORDERS[k], 1000, Fuel, "fuel") do
					FuelLogic.order(saved, Fuel.ORDERS[k], now, Fuel, "fuel")
				end
			end
		end
		for _, e in FuelLogic.step(sim, saved, s, 1, rng, Fuel, boost, attended) do
			if e.kind == "arrive" then
				FuelLogic.setDrive(sim, e.id, DRIVE)
			end
		end
	end
	return (saved.r - saved.c) / MINUTES - (if every then 0 else Store.STAFF.stationmanager.salary)
end
print("\nO que o gerente acrescenta, já pago, com frentista")
for n = 1, 4 do
	for _, every in { 15, 30, 60, 120 } do
		row(`{n} baia(s), dono olha a cada {every} min`, function(b)
			return supplied(n, b, nil, true) - supplied(n, b, every, true)
		end)
	end
end
print("\nÓleo: lucro por minuto com frentista")
for n = 1, 4 do
	row(`{n} baia(s)`, function(b)
		local cars = 0
		play({ fuel = n }, b, 1, true, nil, function()
			cars += 1
		end)
		local p = Products.get(Fuel.OIL)
		return cars / MINUTES * Fuel.OIL_CHANCE * (p.refPrice - p.boxCost / p.unitsPerBox)
	end)
end
