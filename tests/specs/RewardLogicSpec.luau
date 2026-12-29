--[[
	Recompensas P1 (V50): datas, calendário, sequência, resgate único, teto
	de emissão, inventário de presentes e a regra dos diamantes.
]]
local fs = require("@lune/fs")
local Calendar = require("../../src/shared/Logic/CalendarLogic")
local Catalog = require("../../src/shared/Config/Catalog")
local MemoryStore = require("../mocks/MemoryStore")
local Products = require("../../src/shared/Config/Products")
local ProfileSchema = require("../../src/server/Core/ProfileSchema")
local ProfileSession = require("../../src/server/Core/ProfileSession")
local RewardLogic = require("../../src/shared/Logic/RewardLogic")
local Rewards = require("../../src/shared/Config/Rewards")

local OFFSET = Rewards.UTC_OFFSET_HOURS

local function day(y: number, m: number, d: number): number
	return Calendar.fromDate(y, m, d)
end

local function claim(state: any, source: string, today: number, level: number?)
	return RewardLogic.claim(state, source, 7, today, today * 86400, level or 1, Rewards)
end

return function(t)
	t.describe("CalendarLogic", function()
		t.it("ida e volta de 1970 a 2100, sem pular nem repetir dia", function()
			local expected = { y = 1970, m = 1, d = 1 }
			for n = 0, day(2100, 12, 31) do
				local date = Calendar.toDate(n)
				if
					date.y ~= expected.y
					or date.m ~= expected.m
					or date.d ~= expected.d
					or Calendar.fromDate(date.y, date.m, date.d) ~= n
				then
					error(`dia {n}: {Calendar.key(date)}`)
				end
				expected.d += 1
				if expected.d > Calendar.daysInMonth(expected.y, expected.m) then
					expected = { y = expected.y, m = expected.m + 1, d = 1 }
					if expected.m > 12 then
						expected = { y = expected.y + 1, m = 1, d = 1 }
					end
				end
			end
		end)

		t.it("meses de 28, 29, 30 e 31 dias e dia da semana", function()
			t.eq(Calendar.daysInMonth(2027, 2), 28)
			t.eq(Calendar.daysInMonth(2028, 2), 29)
			t.eq(Calendar.daysInMonth(2100, 2), 28)
			t.eq(Calendar.daysInMonth(2000, 2), 29)
			t.eq(Calendar.daysInMonth(2026, 11), 30)
			t.eq(Calendar.daysInMonth(2026, 12), 31)
			t.eq(Calendar.weekday(day(2026, 12, 29)), 2, "terça-feira")
		end)

		t.it("o dia vira à meia-noite de Brasília", function()
			local midnightUtc = day(2026, 12, 30) * 86400
			t.eq(
				Calendar.key(Calendar.toDate(Calendar.dayNumber(midnightUtc, OFFSET))),
				"2026-12-29"
			)
			t.eq(Calendar.untilNext(midnightUtc, OFFSET), 3 * 3600)
			t.eq(
				Calendar.key(Calendar.toDate(Calendar.dayNumber(midnightUtc + 3 * 3600, OFFSET))),
				"2026-12-30"
			)
			t.eq(Calendar.untilNext(midnightUtc + 3 * 3600, OFFSET), 86400)
		end)
	end)

	t.describe("Rewards (configuração)", function()
		local function each(fn: (any, string) -> ())
			for d, r in Rewards.TEMPLATE do
				fn(r, `dia {d}`)
			end
			fn(Rewards.LAST_DAY, "último dia")
			for k, r in Rewards.YEARLY do
				fn(r, k)
			end
			for k, r in Rewards.EXACT do
				fn(r, k)
			end
			for i, set in Rewards.STREAK_SETS do
				t.eq(#set, 7, `conjunto {i} tem 7 dias`)
				for d, list in set do
					for _, r in list do
						fn(r, `sequência {i}, dia {d}`)
					end
				end
			end
		end

		t.it("31 dias, só tipos permitidos e nunca diamantes", function()
			t.eq(#Rewards.TEMPLATE, 31)
			t.eq(Rewards.KINDS.diamonds, nil)
			t.eq(Rewards.KINDS.gems, nil)
			each(function(r, where)
				t.truthy(Rewards.KINDS[r.kind], `{where}: tipo {r.kind}`)
			end)
			for _, path in
				{
					"src/shared/Config/Rewards.luau",
					"src/shared/Logic/RewardLogic.luau",
					"src/server/Services/RewardService.luau",
					"src/server/Services/MissionService.luau",
					"src/server/Services/ShopService.luau",
				}
			do
				t.falsy(string.find(fs.readFile(path), "%.diamonds"), `{path} mexe em diamantes`)
			end
		end)

		t.it("todo item existe, não é parede nem piso e cabe no limite", function()
			local function item(id: string, where: string)
				local found = Catalog.get(id)
				t.truthy(found, `{where}: item {id}`)
				t.truthy(found.layer == "object", `{where}: {id} é {found.layer}`)
			end
			each(function(r, where)
				if r.kind == "item" then
					if r.pool then
						t.truthy(Rewards.POOLS[r.pool], `{where}: grupo {r.pool}`)
					else
						item(r.id, where)
					end
				elseif r.kind == "goods" then
					local p = Products.get(r.id)
					t.truthy(p and p.unlockLevel == 1, `{where}: mercadoria {r.id}`)
				end
			end)
			for pool, list in Rewards.POOLS do
				for _, id in list do
					item(id, pool)
				end
			end
		end)

		t.it("o último dia do mês é sempre grande prêmio, em 28, 29, 30 e 31", function()
			for _, d in { day(2027, 2, 28), day(2028, 2, 29), day(2026, 11, 30), day(2027, 1, 31) } do
				t.eq(RewardLogic.rewardOn(Calendar.toDate(d), Rewards), Rewards.LAST_DAY)
			end
			t.eq(
				RewardLogic.rewardOn(Calendar.toDate(day(2028, 2, 28)), Rewards),
				Rewards.TEMPLATE[28]
			)
		end)

		t.it("data programada vence data anual, que vence o padrão", function()
			local xmas = Calendar.toDate(day(2027, 12, 25))
			t.eq(RewardLogic.rewardOn(xmas, Rewards).id, "christmas_tree")
			local extra = { ["2027-12-25"] = { kind = "cash", minutes = 5 } }
			t.eq(RewardLogic.rewardOn(xmas, Rewards, extra).kind, "cash")
		end)
	end)

	t.describe("RewardLogic (calendário)", function()
		t.it("resgata uma vez por dia; repetir não entrega de novo", function()
			local s = RewardLogic.new()
			local today = day(2026, 12, 29)
			RewardLogic.visit(s, today)
			t.eq(RewardLogic.ready(s, today), 2, "calendário e sequência no mesmo dia")
			t.truthy(claim(s, "daily", today))
			for _ = 1, 5 do
				local again, err = claim(s, "daily", today)
				t.eq(again, nil)
				t.eq(err, "already")
			end
			t.truthy(claim(s, "streak", today))
			t.eq(RewardLogic.ready(s, today), 0)
		end)

		t.it("relógio atrasado de outro servidor não reabre um dia", function()
			local s = RewardLogic.new()
			local today = day(2027, 1, 1)
			RewardLogic.visit(s, today)
			claim(s, "daily", today)
			claim(s, "streak", today)
			RewardLogic.visit(s, today - 1)
			t.eq(s.month, "2027-01")
			t.eq(claim(s, "daily", today - 1), nil)
			t.eq(claim(s, "streak", today - 1), nil)
		end)

		t.it("perder um dia perde só aquele; mês novo recomeça sozinho", function()
			local s = RewardLogic.new()
			for _, d in { 27, 28, 30, 31 } do
				RewardLogic.visit(s, day(2026, 12, d))
				t.truthy(claim(s, "daily", day(2026, 12, d)))
			end
			local view = RewardLogic.month(s, day(2026, 12, 31), day(2026, 12, 27), 1, Rewards)
			t.eq(#view, 31)
			t.eq(view[26].s, "before")
			t.eq(view[28].s, "claimed")
			t.eq(view[29].s, "missed")
			t.eq(view[31].s, "claimed")
			RewardLogic.visit(s, day(2027, 1, 1))
			t.eq(next(s.claimed), nil)
			t.truthy(claim(s, "daily", day(2027, 1, 1)))
			local jan = RewardLogic.month(s, day(2027, 1, 1), 0, 1, Rewards)
			t.eq(jan[1].s, "claimed")
			t.eq(jan[2].s, "future")
		end)
	end)

	t.describe("RewardLogic (sequência)", function()
		t.it("sete dias, ciclo novo, recorde, e a virada do mês não quebra", function()
			local s = RewardLogic.new()
			local start = day(2026, 12, 28)
			for n = 0, 7 do
				RewardLogic.visit(s, start + n)
				t.eq(s.streak.count, n % 7 + 1)
				t.truthy(claim(s, "streak", start + n), `dia {n + 1}`)
			end
			t.eq(s.streak.cycles, 1)
			t.eq(s.streak.best, 8)
		end)

		t.it("o 7º dia usa o conjunto do próprio ciclo; o seguinte troca", function()
			local s = RewardLogic.new()
			local start = day(2027, 3, 1)
			local first = nil
			for n = 0, 13 do
				RewardLogic.visit(s, start + n)
				local grants = claim(s, "streak", start + n)
				if n == 6 then
					first = grants
				elseif n == 13 then
					t.eq(#grants, 2)
					t.eq(first[1].kind, "boost")
					t.eq(grants[1].kind, "cash")
				end
			end
			t.eq(s.streak.cycles, 2)
		end)

		t.it("faltar um dia volta ao dia 1 e guarda o recorde", function()
			local s = RewardLogic.new()
			for n = 1, 4 do
				RewardLogic.visit(s, 20000 + n)
			end
			RewardLogic.visit(s, 20006)
			t.eq(s.streak.count, 1)
			t.eq(s.streak.best, 4)
			t.falsy(RewardLogic.visit(s, 20006), "mesmo dia não soma")
		end)
	end)

	t.describe("RewardLogic (economia e inventário)", function()
		t.it("dinheiro do dia nunca passa do teto, em nenhuma data de 4 anos", function()
			for _, level in { 1, 10, 50 } do
				local s = RewardLogic.new()
				local cap = RewardLogic.cashFor(Rewards.DAILY_CASH_CAP_MINUTES, level, Rewards)
				for d = day(2027, 1, 1), day(2030, 12, 31) do
					RewardLogic.visit(s, d)
					local sum = 0
					for _, source in { "daily", "streak" } do
						for _, g in claim(s, source, d, level) or {} do
							sum += if g.kind == "cash" then g.a else 0
						end
					end
					if sum > cap then
						error(`{sum} > {cap}`)
					end
				end
				t.eq(#s.hist, Rewards.HISTORY_MAX)
				t.truthy(RewardLogic.isValid(s))
			end
		end)

		t.it("em média, as recompensas pagam menos de 25 min de loja por dia", function()
			local s = RewardLogic.new()
			local sum, days = 0, 0
			for d = day(2027, 1, 1), day(2027, 12, 31) do
				days += 1
				RewardLogic.visit(s, d)
				for _, source in { "daily", "streak" } do
					for _, g in claim(s, source, d) or {} do
						sum += if g.kind == "cash" then g.a else 0
					end
				end
			end
			local minutes = sum / days / Rewards.CASH_PER_MINUTE
			t.truthy(minutes > 8 and minutes < 25, `média {minutes} min`)
		end)

		t.it("inventário cheio recusa; peça devolvida sempre volta", function()
			local s = RewardLogic.new()
			t.truthy(RewardLogic.invAdd(s, "plant", Rewards.INVENTORY_MAX, Rewards))
			t.falsy(RewardLogic.invAdd(s, "lamp", 1, Rewards))
			t.eq(s.inv.lamp, nil)
			t.truthy(RewardLogic.invAdd(s, "lamp", 1, Rewards, true))
			t.truthy(RewardLogic.invTake(s, "lamp"))
			t.falsy(RewardLogic.invTake(s, "lamp"))
		end)

		t.it("impulso soma tempo, não força, e respeita os tetos", function()
			local s = RewardLogic.new()
			RewardLogic.addBoost(s, 20, 900, Rewards)
			RewardLogic.addBoost(s, 25, 900, Rewards)
			t.eq(RewardLogic.boostPct(s), 25)
			t.eq(s.boost.left, 1800)
			RewardLogic.addBoost(s, 999, 1e6, Rewards)
			t.eq(s.boost.pct, Rewards.BOOST_MAX_PCT)
			t.eq(s.boost.left, Rewards.BOOST_MAX_SECONDS)
			t.truthy(RewardLogic.tickBoost(s, 1e6))
			t.eq(RewardLogic.boostPct(s), 0)
		end)
	end)

	t.describe("Recompensas e salvamento", function()
		local function server(store, jobId, clock)
			return ProfileSession.new({
				store = store,
				schema = ProfileSchema,
				jobId = jobId,
				now = function()
					return clock.now
				end,
				lockTimeout = 300,
			})
		end

		t.it("dois servidores: só um consegue gravar o resgate do dia", function()
			local store, clock = MemoryStore.new(), { now = 1000 }
			local a, b = server(store, "A", clock), server(store, "B", clock)
			local one = a:load("user_1")
			local _, status = b:load("user_1")
			t.eq(status, "locked")
			-- A trava de A vence (servidor travado) e B assume.
			clock.now += 301
			local two = b:load("user_1")
			local today = day(2026, 12, 29)
			for _, session in { one, two } do
				session.data.rewards = RewardLogic.new()
				RewardLogic.visit(session.data.rewards, today)
				t.truthy(claim(session.data.rewards, "daily", today))
				session.data.personal.cash += 100
			end
			t.eq(b:save(two), "ok")
			t.eq(a:save(one), "lost_lock")
			local saved = store:peek("user_1").data
			t.eq(saved.personal.cash, ProfileSchema.STARTING_CASH + 100)
			t.eq(claim(saved.rewards, "daily", today), nil, "resgate vale após reconectar")
		end)

		t.it("falha ao salvar: marca e prêmio ficam juntos, sem metade", function()
			local store, clock = MemoryStore.new(), { now = 1000 }
			local a = server(store, "A", clock)
			local session = a:load("user_1")
			session.data.rewards = RewardLogic.new()
			local today = day(2026, 12, 29)
			RewardLogic.visit(session.data.rewards, today)
			claim(session.data.rewards, "daily", today)
			RewardLogic.invAdd(session.data.rewards, "plant", 1, Rewards)
			store.failNext = 1
			t.eq(a:save(session), "error")
			t.eq(store:peek("user_1").data.rewards, nil)
			t.eq(a:save(session), "ok")
			local r = store:peek("user_1").data.rewards
			t.eq(r.inv.plant, 1)
			t.eq(r.last, today)
		end)

		t.it("perfil recusa estado corrompido e aceita quem nunca teve", function()
			local p = ProfileSchema.default(1)
			t.truthy(ProfileSchema.validate(p))
			p.rewards = RewardLogic.new()
			t.truthy(ProfileSchema.validate(p))
			p.rewards.inv.plant = -1
			t.falsy((ProfileSchema.validate(p)))
		end)
	end)
end
