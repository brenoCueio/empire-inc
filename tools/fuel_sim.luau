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

local function play(count, boost: number, lure: number, attended: boolean, tanks): number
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
for _, kind in { "ev", "air", "wash" } do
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
