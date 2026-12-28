--[[
	Tutorial dos 30 minutos (cap. 4): reconhece o que já foi feito, pula e
	retoma do primeiro passo que falta.
]]
local Tutorial = require("../../src/shared/Config/Tutorial")
local TutorialLogic = require("../../src/shared/Logic/TutorialLogic")
local Store = require("../../src/shared/Config/Store")
local Strings = require("../../src/shared/Localization/Strings")

local function profile(step: string): any
	return {
		tutorial = { step = step },
		estate = { layout = {} },
		shop = {
			stock = {},
			dock = {},
			cargo = {},
			shelves = {},
			staff = {},
			deliveries = {},
			lotSeq = 0,
			stats = {},
		},
	}
end

return function(t)
	t.describe("Tutorial dos primeiros 30 minutos", function()
		t.it("cada passo tem título e texto nas duas línguas", function()
			for _, step in Tutorial.STEPS do
				if step ~= "done" then
					for _, lang in { "pt-br", "en" } do
						t.truthy(
							Strings.TABLES[lang][`tutorial.{step}.title`],
							`{lang} {step}.title`
						)
						t.truthy(Strings.TABLES[lang][`tutorial.{step}.body`], `{lang} {step}.body`)
					end
				end
			end
		end)

		t.it("parado no passo atual enquanto ele não é cumprido", function()
			local p = profile("build")
			t.eq(TutorialLogic.advance(p, Tutorial.STEPS, Store), false)
			t.eq(p.tutorial.step, "build")
		end)

		t.it("quem já construiu balcão e expositor pula esses passos", function()
			local p = profile("build")
			p.estate.layout = {
				a = { i = "checkout", x = 1, z = 1, r = 0, t = 1 },
				b = { i = "shelf", x = 3, z = 1, r = 0, t = 1 },
			}
			p.brand = { name = "Loja do Breno" }
			t.eq(TutorialLogic.advance(p, Tutorial.STEPS, Store), true)
			t.eq(p.tutorial.step, "order")
			p.shop.dock = { pasta = 2 }
			TutorialLogic.advance(p, Tutorial.STEPS, Store)
			t.eq(p.tutorial.step, "stock")
			p.shop.shelves = { b = { p = "pasta", u = 12 } }
			p.shop.open = true
			p.shop.stats = { sales = 1, customers = 1, units = 1 }
			p.shop.staff = { cashier = 1 }
			TutorialLogic.advance(p, Tutorial.STEPS, Store)
			t.eq(p.tutorial.step, "done")
		end)

		t.it("boas-vindas só avança com OK", function()
			local p = profile("welcome")
			p.estate.layout = { a = { i = "wall", x = 1, z = 1, r = 0, t = 1 } }
			t.eq(TutorialLogic.advance(p, Tutorial.STEPS, Store), false)
			t.eq(p.tutorial.step, "welcome")
		end)

		t.it("pular e retomar do primeiro passo que falta", function()
			local p = profile("counter")
			p.estate.layout = { a = { i = "wall", x = 1, z = 1, r = 0, t = 1 } }
			t.eq(TutorialLogic.skip(p), true)
			t.eq(p.tutorial.step, "done")
			t.eq(p.tutorial.skipped, true)
			t.eq(TutorialLogic.skip(p), false)
			t.eq(TutorialLogic.resume(p, Tutorial.STEPS, Store), true)
			t.eq(p.tutorial.step, "brand")
			t.eq(p.tutorial.skipped, nil)
		end)

		t.it("posição no cartão não conta boas-vindas", function()
			local at, total = TutorialLogic.position("build", Tutorial.STEPS)
			t.eq(at, 1)
			t.eq(total, #Tutorial.STEPS - 2)
			t.eq((TutorialLogic.position("welcome", Tutorial.STEPS)), 0)
		end)
	end)
end
