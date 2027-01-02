--!nocheck
-- Simula as máquinas que vendem sozinhas com a regra de verdade
-- (Logic/MachineLogic) e mostra ganho e retorno com e sem energia e
-- manutenção, que continuam DESLIGADAS no jogo. Rodar da raiz do repo:
--   lune run tools/machine_sim.luau
local Catalog = require("../src/shared/Config/Catalog")
local Machines = require("../src/shared/Config/Machines")
local Products = require("../src/shared/Config/Products")
local MachineLogic = require("../src/shared/Logic/MachineLogic")

local HOURS = 4
local function rngFrom(state)
	return function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

-- Produtos de preço médio, um por espaço, com o repositor passando de 5 em 5 min.
local function play(ids, level)
	local layout, goods = {}, {}
	for n, id in ids do
		layout[`p{n}`] = { i = id }
		local list = {}
		for _, p in Products.LIST do
			if Machines.accepts(id, p) then
				table.insert(list, p)
			end
		end
		table.sort(list, function(a, b)
			return a.refPrice < b.refPrice or (a.refPrice == b.refPrice and a.id < b.id)
		end)
		goods[`p{n}`] = list
	end
	local shop = { stock = {} }
	MachineLogic.reconcile(shop, layout, Products, Machines)
	local sim, rng, lost = MachineLogic.newSim(), rngFrom(11), 0
	for second = 0, HOURS * 3600 - 1 do
		if second % 300 == 0 then
			for pid, m in shop.machines.list do
				m.l = level
				local spec = Machines.LIST[layout[pid].i]
				for k, slot in m.s do
					local at = #goods[pid] * k // (#m.s + 1) + 1
					slot.p = goods[pid][math.min(at, #goods[pid])].id
					slot.u = MachineLogic.capacity(spec, level, Machines)
				end
			end
		end
		for _, v in sim.visitors do
			MachineLogic.arrived(sim, v.id, true)
		end
		for _, e in MachineLogic.step(sim, shop, layout, 1, rng, Products, Machines, 1) do
			if e.kind == "leave" and e.cause then
				lost += 1
			end
		end
	end
	local out = { n = 0, profit = 0, energy = 0, repair = 0, price = 0, lost = lost }
	for pid, m in shop.machines.list do
		local id = layout[pid].i
		local spec = Machines.LIST[id]
		out.n += m.n
		out.profit += m.r - m.c
		out.energy += spec.energy * 60 * HOURS
		out.repair += spec.repair * m.n / 100
		out.price += Catalog.get(id).price
		for l = 2, level do
			out.price += Machines.LEVELS[l].cost * Catalog.get(id).price
		end
	end
	return out
end

local function line(name, r)
	local minutes = HOURS * 60
	local gross = r.profit / minutes
	local net = (r.profit - r.energy - r.repair) / minutes
	print(
		string.format(
			"| %s | $%d | %.1f | $%.1f | %d min | $%.1f | %d min | %d |",
			name,
			r.price,
			r.n / minutes,
			gross,
			r.price / gross,
			net,
			r.price / net,
			r.lost
		)
	)
end

print(
	"| Máquina | Investido | Un./min | Lucro bruto/min | Retorno | Com energia e manutenção | Retorno | Desistências em 4 h |"
)
print("|---|---|---|---|---|---|---|---|")
local ids = {}
for id in Machines.LIST do
	table.insert(ids, id)
end
table.sort(ids)
for _, id in ids do
	line(`{id} nível 1`, play({ id }, 1))
end
line("vending_machine nível 5", play({ "vending_machine" }, 5))
line(
	"4 iguais (refrigerante)",
	play({ "vending_machine", "vending_machine", "vending_machine", "vending_machine" }, 1)
)
line(`as {#ids} no mesmo terreno, nível 1`, play(ids, 1))
line(`as {#ids} no mesmo terreno, nível 5`, play(ids, 5))
