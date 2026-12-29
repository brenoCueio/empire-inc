--[[
	Painel administrativo (V50, P4): cada pedido é conferido e remontado,
	diamantes só onde podem e datas passadas nunca mudam.
]]
local AdminLogic = require("../../src/shared/Logic/AdminLogic")
local Calendar = require("../../src/shared/Logic/CalendarLogic")
local Environment = require("../../src/shared/Config/Environment")
local LiveLogic = require("../../src/shared/Logic/LiveLogic")
local Strings = require("../../src/shared/Localization/Strings")

local TODAY = Calendar.fromDate(2027, 1, 10)
local CONTEXT = { today = TODAY, now = 1000, by = "7", id = "camp1" }

local function run(doc: any, action: any, payload: any): string?
	local change, err = AdminLogic.change(action, payload, CONTEXT)
	if not change then
		return err
	end
	return change(doc)
end

local function with(base: any, over: any): any
	local out = table.clone(base)
	for k, v in over do
		out[k] = v
	end
	return out
end

return function(t)
	t.describe("Painel administrativo", function()
		t.it("só administradores, nunca na produção", function()
			local admins = { [7] = true }
			t.truthy(Environment.devToolsAllowedFor("test", false, 7, admins))
			t.falsy(Environment.devToolsAllowedFor("test", false, 8, admins))
			t.falsy(Environment.devToolsAllowedFor("prod", false, 7, admins))
			t.falsy(Environment.devToolsAllowedFor("dev", false, 7, admins))
		end)

		t.it("prêmios: limites, itens que existem e sem campos a mais", function()
			local function ok(r: any, calendar: boolean): boolean
				return AdminLogic.reward(r, calendar) ~= nil
			end
			t.truthy(ok({ kind = "gems", n = 5 }, false))
			t.falsy(ok({ kind = "gems", n = 5 }, true))
			t.truthy(ok({ kind = "cash", n = 60 }, true))
			t.falsy(ok({ kind = "cash", n = 61 }, true))
			t.falsy(ok({ kind = "cash", n = AdminLogic.MAX_CASH + 1 }, false))
			for _, n in { 0, -1, 1.5, 0 / 0, math.huge, "5" } :: { any } do
				t.falsy(ok({ kind = "cash", n = n }, false), tostring(n))
			end
			t.falsy(ok({ kind = "item", id = "nada", n = 1 }, false))
			t.falsy(ok({ kind = "item", id = 5, n = 1 }, false))
			t.falsy(ok({ kind = "outro", n = 1 }, false))
			local r = AdminLogic.reward({ kind = "item", id = "jukebox", n = 1, x = {} }, false)
			t.eq(r.x, nil)
		end)

		t.it("calendário só muda datas futuras", function()
			local doc = LiveLogic.normalize(nil)
			local p = { date = "2027-01-11", reward = { kind = "delivery", n = 1 } }
			t.eq(run(doc, "calendarSet", p), nil)
			t.eq(doc.calendar["2027-01-11"].kind, "delivery")
			for _, date in { "2027-01-10", "2020-01-01", "2027-02-30", "x", "2030-01-01" } do
				t.eq(run(doc, "calendarSet", with(p, { date = date })), "date", date)
			end
			t.eq(run(doc, "calendarClear", { date = "2027-01-11" }), nil)
			t.eq(next(doc.calendar), nil)
		end)

		t.it("eventos não se sobrepõem e podem ser desligados", function()
			local doc = LiveLogic.normalize(nil)
			local p = { id = "carnival", from = "2027-01-12", to = "2027-01-15" }
			t.eq(run(doc, "eventAdd", p), nil)
			t.eq(
				run(doc, "eventAdd", with(p, { from = "2027-01-15", to = "2027-01-16" })),
				"overlap"
			)
			t.eq(run(doc, "eventAdd", with(p, { to = "2027-01-11" })), "date")
			t.eq(run(doc, "eventAdd", with(p, { id = "nada" })), "event")
			t.eq(run(doc, "eventToggle", { key = "carnival_2027-01-12", on = false }), nil)
			t.eq(doc.off["carnival_2027-01-12"], true)
			t.eq(run(doc, "eventToggle", { key = "carnival_2027-01-12", on = true }), nil)
			t.eq(doc.off["carnival_2027-01-12"], nil)
		end)

		t.it("código nunca é reaproveitado", function()
			local doc = LiveLogic.normalize(nil)
			local p = {
				code = "natal1",
				from = "2027-01-10",
				to = "2027-01-20",
				max = 5,
				per = 1,
				rewards = { { kind = "gems", n = 5 } },
			}
			t.eq(run(doc, "codeAdd", p), nil)
			t.eq(doc.codes.NATAL1.by, "7")
			t.eq(run(doc, "codeAdd", p), "exists")
			t.eq(run(doc, "codeAdd", with(p, { code = "a b" })), "code")
			t.eq(run(doc, "codeAdd", with(p, { code = "OUTRO", per = 0 })), "limit")
			t.eq(run(doc, "codeAdd", with(p, { code = "OUTRO", rewards = {} })), "reward")
			t.eq(run(doc, "codeToggle", { code = "NATAL1", on = false }), nil)
			t.eq(doc.codes.NATAL1.on, false)
			t.eq(run(doc, "codeToggle", { code = "NAOTEM", on = false }), "code")
		end)

		t.it("pedido estranho é recusado", function()
			local doc = LiveLogic.normalize(nil)
			t.eq(run(doc, "apagar", {}), "action")
			t.eq(run(doc, "codeAdd", 5), "action")
			for _, action in { "calendarSet", "eventAdd", "eventToggle", "codeAdd", "campaignAdd" } do
				t.truthy(run(doc, action, {}) ~= nil, action)
			end
			local _, err = AdminLogic.send({ userId = -1 })
			t.eq(err, "player")
			t.truthy(#AdminLogic.summary({ a = string.rep("x", 999), b = { { c = 1 } } }) <= 160)
		end)

		t.it("limpeza tira só o que venceu há tempo", function()
			local doc = LiveLogic.normalize({
				calendar = { ["2027-01-02"] = {}, ["2026-10-01"] = {} },
				codes = { VELHO = { to = "2026-01-01" }, NOVO = { to = "2027-01-01" } },
				off = { ["carnival_2025-02-05"] = true, ["newyear_2026-12-27"] = true },
			})
			AdminLogic.prune(doc, TODAY)
			t.truthy(
				doc.calendar["2027-01-02"] and doc.codes.NOVO and doc.off["newyear_2026-12-27"]
			)
			t.falsy(doc.calendar["2026-10-01"] or doc.codes.VELHO or doc.off["carnival_2025-02-05"])
		end)

		t.it("toda mensagem pronta tem texto nas duas línguas", function()
			for _, id in AdminLogic.MESSAGES do
				for _, locale in { "pt-br", "en" } do
					local key = "gift.msg." .. id
					t.truthy(Strings.get(key, locale) ~= key)
				end
			end
		end)
	end)
end
