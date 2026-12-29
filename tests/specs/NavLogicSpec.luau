--!strict
local NavLogic = require("../../src/shared/Logic/NavLogic")
local ShopLogic = require("../../src/shared/Logic/ShopLogic")
local Products = require("../../src/shared/Config/Products")
local Store = require("../../src/shared/Config/Store")
local DemoMall = require("../../src/shared/Config/DemoMall")

local function rngFrom(seed: number): () -> number
	local state = seed
	return function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

-- Planta do shopping como o servidor monta (pids na ordem das entradas).
local function mallLayout(): { [string]: any }
	local layout = {}
	for n, entry in DemoMall.entries() do
		layout[`p{n}`] =
			{ i = entry.i, x = entry.x, z = entry.z, f = entry.f or 0, r = entry.r or 0, t = 1 }
	end
	return layout
end

return function(t)
	t.describe("NavLogic (navegação dos NPCs, rodada 15:40)", function()
		t.it("vizinhos de número nunca ficam no mesmo ponto da prateleira ou da porta", function()
			for id = 1, 40 do
				t.truthy(NavLogic.lateral(id, 1.2, 3) ~= NavLogic.lateral(id + 1, 1.2, 3))
				t.truthy(math.abs(NavLogic.lateral(id, 1.8, 5)) <= 1.8)
			end
			t.eq(NavLogic.lateral(7, 1.2, 1), 0)
		end)

		t.it("pontos livres em volta começam pelo lado de quem chega", function()
			local spots = NavLogic.around(0, 0, { 2.5, 4.5 }, 10, 0)
			t.eq(#spots, 16)
			t.truthy(math.abs(spots[1].x - 2.5) < 1e-6 and math.abs(spots[1].z) < 1e-6)
			t.truthy(math.abs(spots[9].x - 4.5) < 1e-6)
		end)

		t.it("a espera não acaba enquanto o boneco anda e avança", function()
			t.eq(NavLogic.holdVerdict(true, 1, 60), "wait")
			-- Antes: 20 s e desistia mesmo andando.
			t.eq(NavLogic.holdVerdict(true, 2, 21), "wait")
			t.eq(NavLogic.holdVerdict(true, 10, 30), "release")
			t.eq(NavLogic.holdVerdict(false, 0, 1), "release")
			t.eq(NavLogic.holdVerdict(true, 0, 150), "release")
		end)

		t.it("motivo técnico da desistência no caixa", function()
			t.eq(NavLogic.checkoutCause(false, false), "blockedCheckout")
			t.eq(NavLogic.checkoutCause(nil, true), "stuckCheckout")
			t.eq(NavLogic.checkoutCause(true, false), "farCheckout")
			t.truthy(NavLogic.TECHNICAL.stuckCheckout)
			t.eq(NavLogic.TECHNICAL.queueFull, nil)
		end)

		t.it("com vários caixas a fila cresce para trás, sem invadir o vizinho", function()
			for behind = 1, 12 do
				local row, side = NavLogic.queueSlot(behind, 4, 3, 6)
				t.eq(side, 0)
				t.truthy(row >= 1 and row <= 6)
			end
			local _, side = NavLogic.queueSlot(5, 1, 3, 6)
			t.truthy(side ~= 0)
		end)

		t.it("relatório conta entradas, compras e desistências por motivo", function()
			local r = NavLogic.newReport(0)
			r.entered, r.bought = 5, 3
			NavLogic.noteLeft(r, "queueFull")
			NavLogic.noteLeft(r, "blockedCheckout")
			local all, technical = NavLogic.totals(r)
			t.eq(all, 2)
			t.eq(technical, 1)
			t.eq(
				NavLogic.format(r, 125),
				"2 min: entraram=5 compraram=3 desistiram=2 (técnicas=1) | blockedCheckout=1 queueFull=1"
			)
		end)

		t.it("shopping: 30 minutos de operação simulada sem desistência técnica", function()
			local layout = mallLayout()
			local shop: any = {
				stock = {},
				deliveries = {},
				lotSeq = 0,
				shelves = {},
				open = true,
				rating = { avg = 4, n = 10 },
				stats = { sales = 0, units = 0, customers = 0, lost = 0 },
				prices = {},
				xp = 0,
				level = 10,
			}
			for _, p in Products.LIST do
				shop.stock[p.id] = 200
			end
			local checkouts = 0
			for _, e in layout do
				if Store.CHECKOUTS[e.i] then
					checkouts += 1
				end
			end
			local sim = ShopLogic.newSim()
			local rng = rngFrom(4242)
			local report = NavLogic.newReport(0)
			ShopLogic.restockAll(shop, layout, Products, Store)
			for second = 1, 30 * 60 do
				-- Repositor: completa as prateleiras a cada 30 s.
				if second % 30 == 0 then
					ShopLogic.restockAll(shop, layout, Products, Store)
				end
				for _, e in ShopLogic.step(sim, shop, layout, 1, rng, Products, Store, checkouts) do
					if e.kind == "arrive" then
						report.entered += 1
					elseif e.kind == "sale" then
						report.bought += 1
					elseif e.kind == "abandon" then
						NavLogic.noteLeft(report, e.cause)
					end
				end
			end
			print(`    shopping, 30 min simulados: {NavLogic.format(report, 1800)}`)
			local _, technical = NavLogic.totals(report)
			t.truthy(report.entered >= 100, `entraram {report.entered}`)
			t.truthy(report.bought >= report.entered // 2, `compraram {report.bought}`)
			t.eq(technical, 0)
		end)
	end)
end
