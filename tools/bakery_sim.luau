--[[
	Simula uma padaria com 1 caixa (com funcionário), 4 vitrines e estoque de
	ingredientes garantido, para comparar comprar pronto com assar. Valores por
	minuto de jogo. Uso: lune run tools/bakery_sim
]]
local Bakery = require("../src/shared/Config/Bakery")
local Products = require("../src/shared/Config/Products")
local Store = require("../src/shared/Config/Store")
local BakeryLogic = require("../src/shared/Logic/BakeryLogic")
local ShopLogic = require("../src/shared/Logic/ShopLogic")

local MINUTES = 120
local SEEDS = 3
local CASES = 4
local TASK = 20 -- segundos por tarefa do padeiro (caminhada incluída)
local DT = 1

local function play(name: string, oven: string?, recipes: { string }, bakers: number)
	local income, cost, units, lost = 0, 0, 0, 0
	for seed = 1, SEEDS do
		local x = seed * 7919
		local function rng(): number
			x = (x * 16807) % 2147483647
			return x / 2147483647
		end
		local shop: any = {
			open = true,
			shelves = {},
			stock = {},
			partial = {},
			dock = {},
			deliveries = {},
			prices = {},
			assign = {},
			xp = 0,
			level = 1,
			rating = { avg = 5, n = 0 },
			stats = { sales = 0, units = 0, customers = 0, lost = 0 },
		}
		local layout: any = {
			door = { i = "wall_door", x = 1, z = 0, r = 0 },
			till = { i = "checkout", x = 2, z = 2, r = 0 },
			rack = { i = "pallet_rack", x = 6, z = 9, r = 0 },
		}
		for k = 1, CASES do
			layout[`c{k}`] = { i = "bread_rack", x = 2 + k * 3, z = 5, r = 0 }
			shop.assign[`c{k}`] = recipes[1 + (k - 1) % #recipes]
		end
		if oven then
			layout.o1 = { i = oven, x = 16, z = 3, r = 0 }
			shop.ovens = { o1 = { s = {}, j = {} } }
			for _, r in Bakery.RECIPES do
				if Bakery.OVENS[oven].groups[r.group] then
					local on = table.find(recipes, r.id) ~= nil
					BakeryLogic.setRecipe(shop, layout, "o1", r.id, on, Bakery)
				end
			end
		end
		local sim = ShopLogic.newSim()
		local wait = 0
		for now = 1, MINUTES * 60 do
			if oven then
				local stock = shop.ovens.o1.s
				for key, cap in Bakery.CAP do
					local p = Products.ingredientFor(key) :: any
					cost += (cap - (stock[key] or 0)) * p.boxCost / (p.unitsPerBox * p.ingredient.per)
					stock[key] = cap
				end
				BakeryLogic.step(shop, layout, DT, Bakery)
				wait -= DT
				if wait <= 0 then
					local plan = BakeryLogic.bakerPlan(shop, layout, Products, Store, Bakery)
					if plan then
						BakeryLogic.bakerApply(shop, layout, plan, Products, Store, Bakery)
						wait = TASK / math.max(1, bakers)
					end
				end
			else
				-- Comprar pronto: o depósito nunca falta.
				for _, id in recipes do
					local p = Products.get(id) :: any
					if (shop.stock[id] or 0) < 2 then
						shop.stock[id] = (shop.stock[id] or 0) + 1
						cost += p.boxCost
					end
				end
			end
			if now % 9 == 0 then
				ShopLogic.restockOne(shop, layout, Products, Store)
			end
			for _, s in ShopLogic.spoil(shop, now, Products, Store) do
				lost += s.lost
			end
			for _, e in ShopLogic.step(sim, shop, layout, DT, rng, Products, Store) do
				if e.kind == "sale" then
					units += e.units
					income += e.amount
				end
			end
		end
	end
	local per = MINUTES * SEEDS
	local wages = bakers * Store.STAFF.baker.salary
	print(
		string.format(
			"| %s | %.1f | $%.1f | $%.1f | $%.1f | $%.1f | %.1f%% |",
			name,
			units / per,
			income / per,
			(income - cost) / per,
			wages,
			(income - cost) / per - wages,
			100 * lost / math.max(1, units + lost)
		)
	)
end

local BASIC = { "bake_roll", "croissant", "cheese_bread", "bake_baguette" }
local FULL = { "bake_cake", "bake_cookie", "croissant", "bake_sausage_roll" }
print(
	"| Padaria | Un./min | Faturamento/min | Lucro bruto/min | Padeiro/min | Depois do padeiro | Vencido |"
)
print("|---|---|---|---|---|---|---|")
play("pronto do fornecedor, pães", nil, BASIC, 0)
play("forno a lenha, pães", "pizza_oven", BASIC, 1)
play("forno industrial, pães", "oven_industrial", BASIC, 1)
play("pronto do fornecedor, com doces", nil, FULL, 0)
play("forno industrial, com doces", "oven_industrial", FULL, 1)
