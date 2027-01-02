--!nocheck
--[[
	Simula o drive-thru do shopping de teste com a regra de verdade
	(Logic/DriveThruLogic) e as receitas de verdade, e compara o lucro da
	comida com o salário do atendente. Uso: lune run tools/drive_sim
]]
local Catalog = require("../src/shared/Config/Catalog")
local DemoMall = require("../src/shared/Config/DemoMall")
local DriveThru = require("../src/shared/Config/DriveThru")
local Estate = require("../src/shared/Config/Estate")
local Store = require("../src/shared/Config/Store")
local BuildLogic = require("../src/shared/Logic/BuildLogic")
local DriveThruLogic = require("../src/shared/Logic/DriveThruLogic")
local Parking = require("../src/shared/Logic/Parking")
local RecipeLogic = require("../src/shared/Logic/RecipeLogic")
local ShopLogic = require("../src/shared/Logic/ShopLogic")

local MINUTES = 240
local SALARY = Store.STAFF.drivethru.salary

local mall = {}
for n, e in DemoMall.entries() do
	mall[`p{n}`] = e
end
local size = Estate.gridCells()
local open = Parking.open(mall, Catalog, BuildLogic, size)
local plan = DriveThruLogic.plan(mall, Catalog, BuildLogic, size, open, DriveThru)
assert(not plan.missing, plan.missing)

local function rngFrom(x: number)
	return function(): number
		x = (x * 16807) % 2147483647
		return x / 2147483647
	end
end

-- items: estações; limit: quantas opções do cardápio ficam ligadas.
local function play(items: { string }, limit: number, boost: number, workers: number)
	local layout, shop = {}, { station = {}, menuOff = {} }
	for n, id in items do
		layout[`s{n}`] = { i = id, x = n * 4, z = 0, r = 0, f = 0 }
		shop.station[`s{n}`] = {}
	end
	local stations = ShopLogic.stations(layout, Store)
	local costs = {}
	for _, st in stations do
		costs[st.pid] = RecipeLogic.MENUS[st.menu].cost
	end
	local function fill()
		for pid, cost in costs do
			for k in cost do
				shop.station[pid][k] = Store.STATION_CAP[k]
			end
		end
	end
	fill()
	-- As opções mais baratas primeiro: o começo de quem tem pouco.
	local all = ShopLogic.recipeChoices(shop, layout, Store)
	local total = #all
	local sim, saved = DriveThruLogic.newSim(), DriveThruLogic.new()
	local rng, cost = rngFrom(7919), 0
	local choices = {}
	for n = 1, math.min(limit, total) do
		choices[n] = all[n]
	end
	for _ = 1, MINUTES * 60 do
		DriveThruLogic.step(sim, saved, {
			plan = plan,
			ready = true,
			rate = 1,
			demand = DriveThru.PULL * math.min(1, #choices / DriveThru.MENU_FULL) * boost,
			cell = Estate.CELL,
			choose = function()
				return ShopLogic.recipeOrder(shop, choices, rng, Store)
			end,
			charge = function(line)
				local res = ShopLogic.assembleLine(shop, line)
				return res and res.price
			end,
		}, 1, DriveThru)
		for pid, list in costs do
			for k, each in list do
				cost += (Store.STATION_CAP[k] - shop.station[pid][k]) * each
			end
		end
		fill()
	end
	return saved.n / MINUTES, saved.r / MINUTES, (saved.r - cost) / MINUTES, #choices
end

print(
	"| Cardápio | Movimento | Atendentes | Carros/min | Faturamento/min | Lucro da comida/min | Salário/min | Sobra/min |"
)
print("|---|---|---|---|---|---|---|---|")
local MENUS = {
	{ "1 lanche", { "griddle" }, 1 },
	{ "1 sorvete", { "icecream_freezer" }, 1 },
	{ "2 lanches", { "griddle" }, 2 },
	{ "2 sorvetes", { "icecream_freezer" }, 2 },
	{ "chapa inteira", { "griddle" }, 99 },
	{ "sorvete inteiro", { "icecream_freezer" }, 99 },
	{ "açaí inteiro", { "acai_station" }, 99 },
	{ "pratos", { "kitchen_line" }, 99 },
	{ "tudo", { "griddle", "icecream_freezer", "acai_station" }, 99 },
}
for _, m in MENUS do
	for _, move in
		{
			{ "mínimo (50%)", 0.5 },
			{ "baixo (92%)", 0.92 }, -- todos pagam estacionamento, sem divulgação
			{ "médio (130%)", 1.3 },
			{ "alto (200%)", 2 }, -- teto da divulgação
		}
	do
		for workers = 1, Store.STAFF.drivethru.max do
			local cars, income, profit, n = play(m[2], m[3], move[2], workers)
			print(
				string.format(
					"| %s (%d opções) | %s | %d | %.2f | $%.1f | $%.1f | $%d | $%.1f |",
					m[1],
					n,
					move[1],
					workers,
					cars,
					income,
					profit,
					SALARY * workers,
					profit - SALARY * workers
				)
			)
		end
	end
end
