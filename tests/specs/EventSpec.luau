--[[
	Eventos, códigos e diamantes (V50, P3): datas, virada de ano, progresso,
	enfeite só na praça e a regra de que só quatro origens dão diamantes.
]]
local fs = require("@lune/fs")
local Calendar = require("../../src/shared/Logic/CalendarLogic")
local Catalog = require("../../src/shared/Config/Catalog")
local City = require("../../src/shared/Config/City")
local EventLogic = require("../../src/shared/Logic/EventLogic")
local Events = require("../../src/shared/Config/Events")
local GemLogic = require("../../src/shared/Logic/GemLogic")
local LiveLogic = require("../../src/shared/Logic/LiveLogic")
local Premium = require("../../src/shared/Config/Premium")
local Products = require("../../src/shared/Config/Products")
local RewardLogic = require("../../src/shared/Logic/RewardLogic")
local Rewards = require("../../src/shared/Config/Rewards")
local Strings = require("../../src/shared/Localization/Strings")

local function current(y: number, m: number, d: number, live: any?): string?
	local w = EventLogic.current(Events, live, Calendar.fromDate(y, m, d))
	return w and w.key
end

return function(t)
	t.describe("Eventos", function()
		t.it("cadastro completo, com itens, produtos e textos que existem", function()
			for _, e in Events.LIST do
				t.truthy(e.boost >= 0 and e.boost <= Events.MAX_BOOST, `{e.id}: movimento`)
				t.eq(#e.missions, 3)
				local rewards = { e.gift }
				for _, m in e.missions do
					table.insert(rewards, m.reward)
					t.truthy(m.target > 0)
				end
				for _, r in rewards do
					t.truthy(Rewards.KINDS[r.kind], `{e.id}: {r.kind} não é prêmio de evento`)
					if r.kind == "item" then
						t.truthy(Catalog.get(r.id), `{e.id}: item {r.id}`)
					elseif r.kind == "goods" then
						t.truthy(Products.get(r.id), `{e.id}: produto {r.id}`)
					end
				end
				for _, id in e.hot do
					t.truthy(Products.get(id), `{e.id}: em alta {id}`)
				end
				for _, id in e.props do
					t.truthy(Catalog.get(id), `{e.id}: enfeite {id}`)
				end
				for _, id in e.offers do
					t.truthy(Premium.get(id), `{e.id}: oferta {id}`)
				end
				for _, locale in { "pt-br", "en" } do
					for _, part in { "name", "desc" } do
						local key = `event.{e.id}.{part}`
						t.truthy(Strings.get(key, locale) ~= key, `{key} em {locale}`)
					end
				end
			end
		end)

		t.it("liga e desliga pela data, inclusive na virada do ano", function()
			t.eq(current(2026, 12, 26), "christmas_2026-12-08")
			t.eq(current(2026, 12, 27), "newyear_2026-12-27")
			t.eq(current(2027, 1, 5), "newyear_2026-12-27")
			t.eq(current(2027, 1, 6), nil)
			t.eq(current(2027, 12, 27), "newyear_2027-12-27")
		end)

		t.it("nunca há dois eventos anuais no mesmo dia", function()
			for d = Calendar.fromDate(2027, 1, 1), Calendar.fromDate(2028, 12, 31) do
				local n = 0
				for _, w in EventLogic.windows(Events, nil, d) do
					n += if w.start <= d then 1 else 0
				end
				t.truthy(n <= 1, Calendar.key(Calendar.toDate(d)))
			end
		end)

		t.it("painel programa, vence o anual e desliga", function()
			local live = LiveLogic.normalize({
				events = { a = { id = "carnival", from = "2026-12-28", to = "2026-12-29" } },
			})
			t.eq(current(2026, 12, 28, live), "carnival_2026-12-28")
			t.eq(current(2026, 12, 30, live), "newyear_2026-12-27")
			live.off["newyear_2026-12-27"] = true
			t.eq(current(2026, 12, 30, live), nil)
			live.events.b = { id = "carnival", from = "2026-02-30", to = "x" }
			t.eq(current(2026, 12, 30, live), nil)
			local nextOnes = EventLogic.upcoming(Events, live, Calendar.fromDate(2026, 12, 30), 2)
			t.eq(nextOnes[1].event.id, "carnival")
			t.eq(nextOnes[2].event.id, "easter")
		end)

		t.it("missões contam só o que foi feito no evento e pagam uma vez", function()
			local state = RewardLogic.new()
			local stats = { units = 500, sales = 900, customers = 300 }
			local w = EventLogic.current(Events, nil, Calendar.fromDate(2026, 12, 28))
			t.truthy(EventLogic.sync(state, w, stats))
			t.falsy(EventLogic.sync(state, w, stats))
			t.eq(EventLogic.ready(state, w, stats), 1) -- o presente
			t.eq(EventLogic.blocked(state, w, stats, "m1"), "not_ready")
			t.eq(EventLogic.blocked(state, w, stats, "nada"), "not_ready")
			stats.customers += 40
			t.eq(EventLogic.blocked(state, w, stats, "m1"), nil)
			state.ev.got.m1 = true
			t.eq(EventLogic.blocked(state, w, stats, "m1"), "already")
			t.eq(EventLogic.blocked(state, nil, stats, "gift"), "ended")
			t.truthy(RewardLogic.isValid(state))
			state.ev.base.units = "x"
			t.falsy(RewardLogic.isValid(state))
		end)

		t.it("enfeites ficam dentro da praça pública", function()
			local D = Events.DECOR
			local half = City.PLAZA_SIZE / 2 - City.SIDEWALK
			t.truthy(D.postRadius < half and D.archZ < half and D.archWidth / 2 < half)
			for _, at in D.props do
				t.truthy(math.abs(at[1]) < half and math.abs(at[2]) < half)
			end
		end)
	end)

	t.describe("Códigos", function()
		t.it("formato, validade e limite por jogador", function()
			t.eq(LiveLogic.codeKey(" natal 2026 "), "NATAL2026")
			t.eq(LiveLogic.codeKey("abc"), nil)
			t.eq(LiveLogic.codeKey("NATAL-1"), nil)
			local c = { on = true, from = "2026-12-01", to = "2026-12-31", per = 1 }
			t.eq(LiveLogic.codeError(c, 0, "2026-12-31"), nil)
			t.eq(LiveLogic.codeError(c, 0, "2027-01-01"), "expired")
			t.eq(LiveLogic.codeError(c, 0, "2026-11-30"), "invalid")
			t.eq(LiveLogic.codeError(c, 1, "2026-12-31"), "used")
			t.eq(LiveLogic.codeError(nil, 0, "2026-12-31"), "invalid")
		end)

		t.it("usos antigos só saem quando o código não existe mais", function()
			local state = RewardLogic.new()
			for n = 1, LiveLogic.CODES_KEPT + 5 do
				LiveLogic.use(state, `COD{n}`, n)
			end
			LiveLogic.forget(state, LiveLogic.normalize({ codes = { COD1 = {} } }))
			t.eq(LiveLogic.usedCount(state, "COD1"), 1)
			t.eq(LiveLogic.usedCount(state, "COD2"), 0)
			t.truthy(RewardLogic.isValid(state))
		end)

		t.it("valor exato não gasta o teto do dia; diamante só de origem aceita", function()
			local state = RewardLogic.new()
			local list = { { kind = "cash", amount = 777 }, { kind = "gems", n = 5 } }
			local function give(source: string)
				return RewardLogic.give(state, source, list, "x", 20000, 0, 1, Rewards)
			end
			t.eq(#give("event"), 1)
			local g = give("code")
			t.eq(g[1].a, 777)
			t.eq(g[2].n, 5)
			t.eq(g[2].tx, "x_2")
			t.eq(state.day.cash, 0)
		end)
	end)

	t.describe("Diamantes", function()
		local function profile()
			return { personal = { diamonds = 0 } } :: any
		end
		local function entry(over: any): any
			local e = { id = "a", s = "admin", n = 10, by = "Breno", t = 1 }
			for k, v in over do
				e[k] = v
			end
			return e
		end

		t.it("só quatro origens, sem repetir e com histórico", function()
			local p = profile()
			t.truthy(GemLogic.grant(p, entry({})))
			t.falsy(GemLogic.grant(p, entry({})))
			for _, s in { "daily", "streak", "event", "mission", "sale", "level", "" } do
				t.falsy(GemLogic.grant(p, entry({ id = "b", s = s })), s)
			end
			for _, n in { 0, -1, 1.5, 0 / 0, GemLogic.MAX_PER_GRANT + 1 } do
				t.falsy(GemLogic.grant(p, entry({ id = "c", n = n })))
			end
			t.falsy(GemLogic.grant(p, entry({ id = "d", by = "" })))
			t.eq(p.personal.diamonds, 10)
			t.truthy(GemLogic.isValid(p.gems))
			p.gems.hist[1].s = "daily"
			t.falsy(GemLogic.isValid(p.gems))
		end)

		t.it("nenhum outro arquivo do jogo soma diamantes", function()
			local function scan(dir: string)
				for _, name in fs.readDir(dir) do
					local path = `{dir}/{name}`
					if fs.isDir(path) then
						scan(path)
					elseif not string.find(path, "GemLogic") then
						local source = fs.readFile(path)
						t.falsy(
							string.find(source, "%.diamonds%s*[%+%-]?=%s*[^=]"),
							`{path} mexe em diamantes`
						)
					end
				end
			end
			scan("src/server")
			scan("src/shared/Logic")
		end)
	end)
end
