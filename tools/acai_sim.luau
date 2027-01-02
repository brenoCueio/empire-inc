--[[
	Simula uma açaiteria com 1 caixa e 1 estação sempre abastecida, para comparar
	cardápios. Uso: lune run tools/acai_sim. Mostra $ por minuto de jogo.
]]
local Products = require("../src/shared/Config/Products")
local Store = require("../src/shared/Config/Store")
local RecipeLogic = require("../src/shared/Logic/RecipeLogic")
local ShopLogic = require("../src/shared/Logic/ShopLogic")

local MENU = RecipeLogic.ACAI
local MINUTES = 240
local BEFORE =
	{ "acai", "cream", "cup_300", "cup_500", "cup_700", "granola", "banana", "condensed", "pacoca" }

local function play(name: string, keys: { string }, attended: boolean?)
	local cups, income, cost, lost = 0, 0, 0, 0
	for seed = 1, 3 do
		local x = seed * 7919
		local function rng(): number
			x = (x * 16807) % 2147483647
			return x / 2147483647
		end
		local shop: any = {
			open = true,
			shelves = {},
			stock = {},
			prices = {},
			station = { ac = {} },
			xp = 0,
			level = 1,
			rating = { avg = 5, n = 0 },
			stats = { sales = 0, units = 0, customers = 0, lost = 0 },
		}
		local layout = {
			door = { i = "wall_door", x = 1, z = 0, r = 0, t = 1 },
			till = { i = "checkout", x = 2, z = 2, r = 0, t = 1 },
			ac = { i = "acai_station", x = 6, z = 3, r = 0, t = 1 },
		}
		local sim = ShopLogic.newSim()
		sim.attended = if attended then { ac = true } else nil
		local stock = shop.station.ac
		for _ = 1, MINUTES * 60 do
			for _, k in keys do
				stock[k] = Store.STATION_CAP[k]
			end
			for _, e in ShopLogic.step(sim, shop, layout, 1, rng, Products, Store) do
				if e.kind == "sale" then
					cups += e.units
					income += e.amount
				elseif e.kind == "abandon" then
					lost += 1
				end
			end
			for _, k in keys do
				cost += (Store.STATION_CAP[k] - stock[k]) * MENU.cost[k]
			end
		end
	end
	local per = MINUTES * 3
	print(
		string.format(
			"| %s | %.1f | $%.1f | $%.1f | $%.1f | %.1f |",
			name,
			cups / per,
			income / cups,
			income / per,
			(income - cost) / per,
			lost / per
		)
	)
end

local all = {}
for k in MENU.cost do
	table.insert(all, k)
end
print(
	"| Cardápio | Copos/min | Preço médio | Faturamento/min | Lucro bruto/min | Desistências/min |"
)
print("|---|---|---|---|---|---|")
play("o de antes (3 tamanhos, 4 complementos)", BEFORE)
play("completo (6 tamanhos, 9 sabores, 16 complementos)", all)
play("completo, com atendente (antes do salário)", all, true)
