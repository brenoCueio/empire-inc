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
	t.describe("Missões de introdução", function()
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

		t.it("uma por vez, em ordem; avança várias de uma vez se já cumpridas", function()
			local p = profile()
			t.eq(#MissionLogic.advance(p, Missions, "minimarket"), 0)
			local m, progress = MissionLogic.current(p, Missions, "minimarket")
			t.eq(m.id, "first_order")
			t.eq(progress, 0)
			p.shop.lotSeq = 2
			p.shop.shelves = { a = { p = "pasta", u = 20 } }
			p.shop.stats.customers = 1
			local done = MissionLogic.advance(p, Missions, "minimarket")
			t.eq(#done, 3)
			t.eq(p.missions.index, 4)
			t.eq(MissionLogic.current(p, Missions, "minimarket").id, "first_sale")
		end)

		t.it("progresso limitado ao alvo e fim da lista", function()
			local p = profile()
			p.missions.index = #Missions.LIST + 1
			t.eq(MissionLogic.current(p, Missions, "minimarket"), nil)
			t.eq(#MissionLogic.advance(p, Missions, "minimarket"), 0)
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
