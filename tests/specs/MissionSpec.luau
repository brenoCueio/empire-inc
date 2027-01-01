--!strict
local Missions = require("../../src/shared/Config/Missions")
local Strings = require("../../src/shared/Localization/Strings")
local MissionLogic = require("../../src/shared/Logic/MissionLogic")

local function profile(): any
	return {
		businesses = { minimarket = { cash = 0, revenue = 0, expenses = 0 } },
		shop = {
			lotSeq = 0,
			shelves = {},
			stats = { sales = 0, units = 0, customers = 0, lost = 0 },
			rating = { avg = 0, n = 0 },
			level = 1,
		},
		missions = { index = 1 },
	}
end

return function(t)
	t.describe("Objetivos (Bônus e Conquistas)", function()
		t.it("ids únicos, recompensas inteiras e textos nos dois idiomas", function()
			local seen = {}
			for _, m in Missions.LIST do
				t.falsy(seen[m.id], m.id)
				seen[m.id] = true
				t.truthy(m.reward >= 1 and math.floor(m.reward) == m.reward, m.id)
				for _, locale in { "pt-br", "en" } do
					t.truthy(Strings.TABLES[locale][`mission.{m.id}`], `{locale} {m.id}`)
				end
			end
		end)

		t.it("valem todos ao mesmo tempo; cada um conclui uma vez só", function()
			local p = profile()
			t.eq(#MissionLogic.advance(p, Missions, "minimarket"), 0)
			-- Fora de ordem: a primeira venda antes do primeiro pedido.
			p.shop.stats.sales = 1
			local done = MissionLogic.advance(p, Missions, "minimarket")
			t.eq(#done, 1)
			t.eq(done[1].id, "first_sale")
			t.eq(p.missions.index, 1)
			p.shop.lotSeq = 2
			p.shop.shelves = { a = { p = "pasta", u = 20 } }
			p.shop.stats.customers = 1
			t.eq(#MissionLogic.advance(p, Missions, "minimarket"), 3)
			t.eq(p.missions.index, 5)
			t.eq(#MissionLogic.advance(p, Missions, "minimarket"), 0)
		end)

		t.it("perfil antigo: o que a posição já pagou não paga de novo", function()
			local p = profile()
			p.missions.index = 5
			p.shop.lotSeq = 9
			p.shop.stats = { sales = 30, units = 60, customers = 30, lost = 0 }
			local done = MissionLogic.advance(p, Missions, "minimarket")
			t.eq(#done, 1)
			t.eq(done[1].id, "sales_25")
			t.eq(p.missions.index, 6)
			t.truthy(p.missions.done.first_order)
			p.missions = { index = #Missions.LIST + 1 }
			t.eq(#MissionLogic.advance(p, Missions, "minimarket"), 0)
		end)

		t.it("nenhum fica na tela sem o jogador escolher", function()
			local p = profile()
			t.eq(MissionLogic.tracked(p, Missions, "minimarket"), nil)
			t.falsy(MissionLogic.track(p, Missions, "nao_existe"))
			t.truthy(MissionLogic.track(p, Missions, "sales_25"))
			p.shop.stats.sales = 7
			local m, n = MissionLogic.tracked(p, Missions, "minimarket")
			t.eq(m.id, "sales_25")
			t.eq(n, 7)
			t.truthy(MissionLogic.track(p, Missions, ""))
			t.eq(MissionLogic.tracked(p, Missions, "minimarket"), nil)
			-- Concluir solta o objetivo; concluído não pode ser escolhido.
			MissionLogic.track(p, Missions, "sales_25")
			p.shop.stats.sales = 25
			MissionLogic.advance(p, Missions, "minimarket")
			t.eq(p.missions.track, nil)
			t.falsy(MissionLogic.track(p, Missions, "sales_25"))
		end)

		t.it("abas com objetivos, e painel com progresso limitado ao alvo", function()
			local tabs = {}
			for _, m in Missions.LIST do
				t.truthy(table.find(Missions.TABS, m.tab), m.id)
				tabs[m.tab] = (tabs[m.tab] or 0) + 1
			end
			for _, tab in Missions.TABS do
				t.truthy((tabs[tab] or 0) >= 5, tab)
				t.truthy(Strings.TABLES["pt-br"][`reward.tab.{tab}`], tab)
				t.truthy(Strings.TABLES.en[`reward.tab.{tab}`], tab)
			end
			local p = profile()
			p.shop.stats.sales = 999_999
			p.estate =
				{ floors = 2, layout = { a = { i = "mall_kiosk" }, b = { i = "parking_spot" } } }
			MissionLogic.advance(p, Missions, "minimarket")
			for n, g in MissionLogic.view(p, Missions, "minimarket") do
				t.truthy(g.n <= Missions.LIST[n].target, g.id)
				if table.find({ "first_mall", "first_parking", "floor_2" }, g.id) then
					t.truthy(g.got, g.id)
				end
			end
		end)

		t.it("objetivos de longo prazo medem marca, equipe, segmentos e lucro", function()
			local p: any = profile()
			p.brand = { n = "Loja", c = 1 }
			p.shop.staff = { cashier = 2, stocker = 1 }
			p.businesses = {
				minimarket = { revenue = 9_000, expenses = 1_000 },
				cafe = { revenue = 3_000, expenses = 0 },
				bank = { revenue = 0, expenses = 0 },
			}
			t.eq(MissionLogic.measure(p, "brand", "minimarket"), 1)
			t.eq(MissionLogic.measure(p, "staff", "minimarket"), 3)
			t.eq(MissionLogic.measure(p, "segments", "minimarket"), 2)
			t.eq(MissionLogic.measure(p, "profit", "minimarket"), 11_000)
			t.eq(MissionLogic.measure(p, "fleet", "minimarket"), 1)
			local metrics = {}
			for _, m in Missions.LIST do
				metrics[m.metric] = true
			end
			for metric in metrics do
				t.truthy(type(MissionLogic.measure(p, metric, "minimarket")) == "number", metric)
			end
		end)

		t.it("nota boa exige 20 avaliações", function()
			local p = profile()
			p.shop.rating = { avg = 5, n = 10 }
			t.eq(MissionLogic.measure(p, "goodRating", "minimarket"), 0)
			p.shop.rating = { avg = 4.6, n = 20 }
			t.eq(MissionLogic.measure(p, "goodRating", "minimarket"), 1)
		end)
	end)
end
