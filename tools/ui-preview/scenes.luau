--[[
	Cenas da prévia. Cada uma carrega os controllers de verdade e manda os
	mesmos dados que o servidor mandaria.
]]
local scenes = {}

local function state(ctx, extra)
	local s = {
		locale = ctx.locale,
		environment = "TEST",
		personalCash = 1986324,
		diamonds = 120,
		ownedParcels = {},
		businesses = {},
		recent = {},
		totals = { businessCash = 0, revenue = 0, expenses = 0, profit = 0 },
		tutorialStep = "done",
		devTools = false,
		progression = { level = 4 },
		sandbox = false,
		rewards = {
			ready = 2,
			inv = { giant_hourglass = 2 },
			pend = 0,
			free = 1,
		},
	}
	for k, v in extra or {} do
		s[k] = v
	end
	return s
end

local function rewardsView(ctx, claimed)
	local Logic = ctx.load("src/shared/Logic/RewardLogic")
	local Calendar = ctx.load("src/shared/Logic/CalendarLogic")
	local Rewards = ctx.load("src/shared/Config/Rewards")
	local st = Logic.new()
	local today = Calendar.fromDate(2027, 1, 18)
	for d = today - 3, today do
		Logic.visit(st, d)
		if d ~= today or claimed then
			Logic.claim(st, "daily", 1, d, d * 86400, 12, Rewards)
			Logic.claim(st, "streak", 1, d, d * 86400, 12, Rewards)
		end
	end
	local week = {}
	for p = 1, 7 do
		week[p] = Logic.streakGrants(p, 1, 12, Rewards)
	end
	return {
		date = Calendar.toDate(today),
		first = Calendar.weekday(Calendar.fromDate(2027, 1, 1)),
		next = 30123,
		days = Logic.month(st, today, today - 12, 12, Rewards),
		daily = not claimed,
		streak = {
			count = st.streak.count,
			best = 12,
			cycles = 1,
			ready = not claimed,
			week = week,
		},
		pend = {},
		history = {},
	}
end

local function rewards(tab, claimed, sandbox, party)
	return function(ctx)
		local ClientState = ctx.load("src/client/ClientState")
		local Hud = ctx.load("src/client/Controllers/HudController")
		local R = ctx.load("src/client/Controllers/RewardsController")
		Hud.init()
		R.init()
		Hud.start()
		R.start()
		ClientState.set(state(ctx, { sandbox = sandbox }))
		R.open(tab)
		ctx.remote("RewardsSync").OnClientEvent:Fire(rewardsView(ctx, claimed))
		if party then
			ctx.remote("RewardGranted").OnClientEvent:Fire("streak", {
				{ kind = "cash", a = 4200 },
				{ kind = "item", id = "giant_hourglass", n = 1, big = true },
			})
			ctx.wait(0.8)
		end
		ctx.wait(0.8)
	end
end

scenes.daily = rewards("daily")
scenes.dailyDone = rewards("daily", true, true)
scenes.streak = rewards("streak")
scenes.events = rewards("events")
scenes.codes = rewards("codes")
scenes.party = rewards("daily", true, false, true)
scenes.hud = function(ctx)
	local Hud = ctx.load("src/client/Controllers/HudController")
	Hud.init()
	Hud.start()
	local ClientState = ctx.load("src/client/ClientState")
	ClientState.set(state(ctx, { estate = { slot = 1, parcels = {}, layout = {} } }))
	ctx.wait(0.8)
end

local function settings(tab)
	return function(ctx)
		local ClientState = ctx.load("src/client/ClientState")
		local Hud = ctx.load("src/client/Controllers/HudController")
		local S = ctx.load("src/client/Controllers/SettingsController")
		Hud.init()
		S.init()
		Hud.start()
		S.start()
		ClientState.set(state(ctx))
		S.open(tab)
		ctx.wait(0.8)
	end
end
scenes.graphics = settings("graphics")
scenes.sound = settings("sound")
scenes.general = settings("general")

local function premium(tab, mode, id, party)
	return function(ctx)
		local ClientState = ctx.load("src/client/ClientState")
		local Hud = ctx.load("src/client/Controllers/HudController")
		local P = ctx.load("src/client/Controllers/PremiumController")
		Hud.init()
		P.init()
		Hud.start()
		P.start()
		ClientState.set(state(ctx, {
			sandbox = mode == "sim",
			estate = {
				slot = 1,
				parcels = { ["2,0"] = true, ["2,1"] = true },
				layout = {},
				passes = { "expansionII" },
			},
			premium = {
				mode = mode,
				spots = 4,
				hist = { { id = "a", o = "cash_10k", a = 10000, r = 29, t = 0, s = true } },
			},
		}))
		P.open(tab)
		if id then
			P.detail(id)
		end
		if party then
			ctx.remote("PremiumGranted").OnClientEvent:Fire(party, true)
		end
		ctx.wait(0.9)
	end
end
scenes.premium = premium("highlights", "sim")
scenes.premiumCash = premium("cash", "sim")
scenes.premiumPasses = premium("passes", "off")
scenes.premiumLand = premium("expansions", "sim", "expansionI")
scenes.premiumDiamonds = premium("diamonds", "off")
scenes.premiumParty = premium("cash", "sim", nil, "cash_50k")

return scenes
