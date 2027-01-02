--!strict
local Catalog = require("../../src/shared/Config/Catalog")
local DemoMall = require("../../src/shared/Config/DemoMall")
local DriveThru = require("../../src/shared/Config/DriveThru")
local Estate = require("../../src/shared/Config/Estate")
local Store = require("../../src/shared/Config/Store")
local Build = require("../../src/shared/Logic/BuildLogic")
local Logic = require("../../src/shared/Logic/DriveThruLogic")
local Parking = require("../../src/shared/Logic/Parking")
local RecipeLogic = require("../../src/shared/Logic/RecipeLogic")
local ShopLogic = require("../../src/shared/Logic/ShopLogic")

local N = Estate.gridCells()

local function plan(layout: any): Logic.Plan
	return Logic.plan(layout, Catalog, Build, N, Parking.open(layout, Catalog, Build, N), DriveThru)
end

-- Volta: sobe por x 57, passa por cima em z 10 e desce por x 49.
local function loop(): any
	local layout: any = {}
	local n = 0
	local function road(x: number, z: number)
		n += 1
		layout[`r{n}`] = { i = "road_3", x = x, z = z, f = 0, r = 0 }
	end
	for _, x in { 48, 51, 54, 57 } do
		road(x, 0)
		road(x, 9)
	end
	for _, z in { 3, 6 } do
		road(48, z)
		road(57, z)
	end
	layout.menu = { i = "drive_menu", x = 56, z = 4, f = 0, r = 3 }
	layout.window = { i = "drive_window", x = 51, z = 8, f = 0, r = 0 }
	return layout
end

return function(t: any)
	t.describe("Drive-thru", function()
		t.it("com uma volta completa há caminho, na ordem totem e retirada", function()
			local p = plan(loop())
			t.eq(p.missing, nil)
			t.eq(p.slots[#p.slots].kind, "pickup")
			t.eq(p.slots[#p.slots - 1].kind, "order")
			for i = 2, #p.points do
				local a, b = p.points[i - 1], p.points[i]
				t.eq(math.abs(a.x - b.x) + math.abs(a.z - b.z), 1)
				-- Nunca volta para onde estava: o carro não dá ré.
				local c = p.points[i - 2]
				t.truthy(not c or c.x ~= b.x or c.z ~= b.z)
			end
			t.eq(p.points[1].z, -2)
			t.eq(p.points[#p.points].z, -2)
		end)
		t.it("diz o que falta: peça, entrada, janela fora do caminho ou saída", function()
			local layout = loop()
			layout.menu = nil
			t.eq(plan(layout).missing, "menu")
			layout = loop()
			layout.window = nil
			t.eq(plan(layout).missing, "window")
			layout = loop()
			layout.menu.r = 1 -- de costas para a pista
			t.eq(plan(layout).missing, "entry")
			layout = loop()
			layout.window.r = 2
			t.eq(plan(layout).missing, "reach")
			layout = loop()
			-- Sem a descida a pista vira beco: entra, mas não sai.
			for pid, e in layout do
				if e.x == 48 and e.z == 6 then
					layout[pid] = nil
				end
			end
			t.eq(plan(layout).missing, "exit")
			layout = loop()
			layout.block = { i = "bollard", x = 58, z = 2, f = 0, r = 0 }
			-- O carro dá a volta pelo outro lado até o totem e empaca no poste.
			t.eq(plan(layout).missing, "reach")
		end)
		t.it("janela colada no totem é recusada", function()
			local layout = loop()
			layout.menu = { i = "drive_menu", x = 54, z = 8, f = 0, r = 0 }
			layout.window.x = 52
			t.eq(plan(layout).missing, "close")
		end)
		t.it("shopping: 2 janelas, totem e pelo menos 2 lugares de fila", function()
			local layout = {}
			for n, e in DemoMall.entries() do
				layout[`p{n}`] = e
			end
			local p = plan(layout)
			t.eq(p.missing, nil)
			local kinds = {}
			for _, s in p.slots do
				kinds[s.kind] = (kinds[s.kind] or 0) + 1
			end
			t.truthy((kinds.queue or 0) >= 2, `fila {kinds.queue}`)
			t.eq(kinds.order, 1)
			t.eq(kinds.pay, 1)
			t.eq(kinds.pickup, 1)
		end)

		local function run(seconds: number, charge: (any) -> number?, ready: boolean?)
			local sim, saved = Logic.newSim(), Logic.new()
			local p = plan(loop())
			local seen: { [string]: number } = {}
			local most = 0
			for _ = 1, seconds do
				local events = Logic.step(sim, saved, {
					plan = p,
					ready = ready ~= false,
					rate = 1,
					demand = 30,
					cell = 4,
					choose = function()
						return { p = "x" }
					end,
					charge = charge,
				}, 1, DriveThru)
				for _, e in events do
					seen[e.kind] = (seen[e.kind] or 0) + 1
				end
				local used = {}
				for _, car in sim.cars do
					if car.slot > 0 then
						t.truthy(not used[car.slot], "dois carros no mesmo lugar")
						used[car.slot] = true
					end
				end
				most = math.max(most, #sim.cars)
			end
			return saved, seen, sim, most
		end
		t.it("cada carro pede, paga uma vez, recebe e sai, um por lugar", function()
			local charged = 0
			local saved, seen = run(600, function()
				charged += 1
				return 16
			end)
			t.truthy(saved.n >= 10, `{saved.n} carros`)
			t.eq(saved.n, charged)
			t.eq(saved.r, charged * 16)
			t.truthy(seen.hand <= seen.sale and seen.hand >= seen.sale - 1)
			t.truthy(seen.gone <= seen.exit)
			t.truthy(Logic.isValid(saved))
		end)
		t.it("comida acabou na hora de pagar: sai sem pagar e a fila não trava", function()
			local saved, seen = run(600, function()
				return nil
			end)
			t.eq(saved.n, 0)
			t.eq(seen.sale, nil)
			t.truthy(seen.gone >= 8)
		end)
		t.it("fechado não recebe carro; planta mudada tira os carros sem cobrar", function()
			local _, seen = run(120, function()
				return 1
			end, false)
			t.eq(next(seen), nil)
			local _, _, sim = run(40, function()
				return 1
			end)
			t.truthy(#sim.cars > 0)
			local saved = Logic.new()
			Logic.step(sim, saved, {
				plan = { missing = "exit", points = {}, slots = {} },
				ready = false,
				rate = 1,
				demand = 0,
				cell = 4,
				choose = function()
					return nil
				end,
				charge = function()
					return 1
				end,
			}, 1, DriveThru)
			t.eq(#sim.cars, 0)
			t.eq(saved.r, 0)
		end)
		t.it("3 opções pagam o atendente com folga até no movimento mais baixo", function()
			for item, station in { icecream_freezer = "icecream", griddle = "snack" } do
				local layout = { s = { i = item, x = 0, z = 0, f = 0, r = 0 } }
				local costs = RecipeLogic.MENUS[station].cost
				local stock, x = {}, 7919
				local shop: any = { station = { s = stock } }
				local function rng(): number
					x = (x * 16807) % 2147483647
					return x / 2147483647
				end
				local profit, orders = 0, 400
				for _ = 1, orders do
					for k in costs do
						stock[k] = Store.STATION_CAP[k]
					end
					local choices = ShopLogic.recipeChoices(shop, layout, Store)
					t.eq(#choices, 3)
					local line = ShopLogic.recipeOrder(shop, choices, rng, Store)
					profit += (ShopLogic.assembleLine(shop, line) :: any).price
					for k, each in costs do
						profit -= (Store.STATION_CAP[k] - stock[k]) * each
					end
				end
				-- 8% a menos de movimento: cobrando estacionamento de todos.
				local cars = DriveThru.PULL * 0.92 * 3 / DriveThru.MENU_FULL
				local left = profit / orders * cars - Store.STAFF.drivethru.salary
				t.truthy(left > 5, `{item}: sobra {left} por minuto`)
			end
		end)
		t.it("o pedido sai da estação, baixa ingrediente e respeita o cardápio", function()
			local layout = { g = { i = "griddle", x = 0, z = 0, f = 0, r = 0 } }
			local stock =
				{ bun = 1, hotdog_bun = 0, patty = 5, cheese = 5, lettuce = 100, tomato = 100 }
			local shop: any = { station = { g = stock }, menuOff = { g = { snack_salad = true } } }
			local choices = ShopLogic.recipeChoices(shop, layout, Store)
			t.eq(#choices, 1)
			t.eq(choices[1].size, "snack_burger")
			local line = ShopLogic.recipeOrder(shop, choices, function()
				return 0.99
			end, Store)
			local res, sold = ShopLogic.assembleLine(shop, line)
			t.eq(sold, "snack_burger")
			t.eq((res :: any).price, 16)
			t.eq(stock.bun, 0)
			t.eq(ShopLogic.assembleLine(shop, line), nil)
			t.eq(#ShopLogic.recipeChoices(shop, layout, Store), 0)
		end)
	end)
end
