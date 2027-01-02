--[[
	Cenas da prévia. Cada uma carrega os controllers de verdade e manda os
	mesmos dados que o servidor mandaria.
]]
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local task = require("@lune/task")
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

-- Aba Eventos com um evento em andamento ou só os próximos.
local function withEvent(ctx, view, on)
	local Rewards = ctx.load("src/shared/Config/Rewards")
	local Logic = ctx.load("src/shared/Logic/RewardLogic")
	local Events = ctx.load("src/shared/Config/Events")
	local e = Events.get("harvest")
	view.upcoming = {
		{ id = "carnival", from = { y = 2027, m = 2, d = 5 }, to = { y = 2027, m = 2, d = 17 } },
		{ id = "easter", from = { y = 2027, m = 3, d = 20 }, to = { y = 2027, m = 4, d = 5 } },
	}
	view.campaigns = {
		{ id = "a", m = "update", g = { { kind = "gems", n = 50 }, { kind = "cash", a = 25000 } } },
		{ id = "b", m = "thanks", g = { { kind = "item", id = "jukebox", n = 1 } } },
	}
	view.gems = {
		{ s = "code", n = 25, t = 1798000000 },
		{ s = "admin", n = 95, t = 1797000000 },
	}
	local Missions = ctx.load("src/shared/Config/Missions")
	view.goals, view.track = {}, "sales_1000"
	for i, m in Missions.LIST do
		local got = i % 4 == 1
		table.insert(
			view.goals,
			{ id = m.id, got = got, n = if got then m.target else math.floor(m.target * 0.4) }
		)
	end
	if on then
		local missions = {}
		for i, m in e.missions do
			table.insert(missions, {
				id = m.id,
				stat = m.stat,
				target = m.target,
				n = if i == 3 then 64 else m.target,
				got = i == 1,
				g = Logic.resolve(m.reward, 0, 12, Rewards),
			})
		end
		view.event = {
			id = e.id,
			left = 6,
			boost = e.boost,
			gift = Logic.resolve(e.gift, 0, 12, Rewards),
			got = false,
			missions = missions,
		}
	end
	return view
end

local function rewards(tab, claimed, sandbox, party, event)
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
		ctx.remote("RewardsSync").OnClientEvent
			:Fire(withEvent(ctx, rewardsView(ctx, claimed), event))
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
scenes.events = rewards("events", false, false, false, true)
scenes.eventsSoon = rewards("events")
scenes.help = function(ctx)
	rewards("goals")(ctx)
	local Controller = ctx.load("src/client/Controllers/HelpController")
	Controller.init()
	Controller.open("parking")
	ctx.wait(0.4)
end
scenes.goals = rewards("goals")
scenes.challenges = rewards("challenges")
scenes.achievements = rewards("achievements")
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
		ClientState.set(state(ctx, { admin = true }))
		S.open(tab)
		ctx.wait(0.8)
	end
end
scenes.graphics = settings("graphics")

local ADMIN = {
	calendar = {
		calendar = {
			["2027-02-14"] = { kind = "item", id = "jukebox", n = 1, big = true },
			["2027-02-20"] = { kind = "cash", minutes = 45 },
			["2027-01-05"] = { kind = "delivery", n = 2 },
		},
	},
	events = {
		events = {
			{ key = "a", id = "newyear", from = "2026-12-27", to = "2027-01-05", on = true },
			{ key = "b", id = "carnival", from = "2027-02-05", to = "2027-02-17", on = false },
			{
				key = "c",
				id = "blackfriday",
				from = "2027-03-01",
				to = "2027-03-05",
				on = true,
				extra = true,
			},
		},
	},
	codes = {
		codes = {
			{
				code = "CIDADE2027",
				r = { { kind = "gems", n = 50 }, { kind = "cash", amount = 25000 } },
				from = "2027-01-01",
				to = "2027-01-31",
				max = 5000,
				used = 1234,
				per = 1,
				on = true,
			},
		},
	},
	campaigns = {
		campaigns = {
			{
				id = "x",
				m = "update",
				r = { { kind = "item", id = "jukebox", n = 1 } },
				from = "2027-01-01",
				to = "2027-01-10",
				on = true,
			},
		},
	},
	send = { players = { { id = 3183035033, name = "Jogador Um" }, { id = 99, name = "Ana" } } },
	log = {
		log = {
			{ t = 1798000000, by = 99, a = "codeAdd", p = "code=CIDADE2027 from=2027-01-01" },
			{ t = 1797000000, by = 99, a = "send.failed", p = "tryLater" },
		},
	},
	stats = { stats = {} },
}
for i = 1, 14 do
	ADMIN.stats.stats[i] = {
		date = string.format("2027-01-%02d", i + 4),
		n = {
			active = 20 + i * 7 % 31,
			new = 9,
			d1 = 4,
			d7 = 2,
			daily = 18,
			cash = 91000,
			gems = 75,
		},
	}
end
for tab, d in ADMIN do
	d.tab, d.today = tab, "2027-01-18"
	scenes["admin_" .. tab] = function(ctx)
		local ClientState = ctx.load("src/client/ClientState")
		local Hud = ctx.load("src/client/Controllers/HudController")
		local A = ctx.load("src/client/Controllers/AdminController")
		Hud.init()
		A.init()
		Hud.start()
		A.start()
		ClientState.set(state(ctx, { admin = true }))
		A.open(tab)
		ctx.remote("AdminSync").OnClientEvent:Fire(d)
		ctx.wait(0.8)
	end
end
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

-- A prévia não tem a câmera aérea do Construir.
local function noCamera(ctx)
	local nothing = function() end
	ctx.stub(
		"src/client/UI/BuildCamera",
		setmetatable({}, {
			__index = function()
				return nothing
			end,
		})
	)
end

-- Telas da empresa com o estado de um shopping montado pelo teste do servidor.
local function company(controller, prepare)
	return function(ctx)
		noCamera(ctx)
		local ClientState = ctx.load("src/client/ClientState")
		local Hud = ctx.load("src/client/Controllers/HudController")
		local C = ctx.load("src/client/Controllers/" .. controller)
		Hud.init()
		if C ~= Hud then
			C.init()
		end
		Hud.start()
		if C ~= Hud then
			task.spawn(C.start) -- alguns ficam em laço
		end
		local s = serde.decode("json", fs.readFile("tools/ui-preview/state.json"))
		s.locale = ctx.locale
		ClientState.set(s)
		prepare(C, ctx)
		ctx.wait(0.8)
	end
end
scenes.finance = company("HudController", function(C)
	C.press("finance")
end)
scenes.store = company("StoreController", function(C)
	C.toggle()
end)
for scene, button in { storeStaff = "StaffTab", storeBrand = "BrandTab", storePrices = "PriceTab" } do
	scenes[scene] = company("StoreController", function(C, ctx)
		C.toggle()
		ctx.press(button)
	end)
end
local function parking(missing)
	return company("ParkingController", function(C, ctx)
		local ClientState = ctx.load("src/client/ClientState")
		local s = ClientState.get()
		s.parking = {
			mode = if missing then "free" else "buyers",
			spots = 49,
			covered = if missing then 0 else 40,
			missing = missing,
			inside = 12,
			paid = 23,
			earned = 184,
		}
		ClientState.set(s)
		C.open()
	end)
end
scenes.parking = parking(nil)
local function fuel(state)
	return company("FuelController", function(C, ctx)
		local ClientState = ctx.load("src/client/ClientState")
		local s = ClientState.get()
		s.fuel = state
		ClientState.set(s)
		C.open()
	end)
end
scenes.fuel = fuel({
	types = {
		fuel = { l = 620, cap = 1000 },
		ethanol = { l = 300, cap = 1000 },
		diesel = { l = 900, cap = 1000 },
	},
	bays = 2,
	working = 2,
	count = { fuel = 2, ev = 1, air = 1, wash = 1, vacuum = 1 },
	sold = {
		oil = { n = 6, r = 390 },
		air = { n = 5, r = 30 },
		vacuum = { n = 7, r = 70 },
		ev = { n = 9, r = 228 },
		wash = { n = 14, r = 350 },
	},
	lure = 20,
	store = true,
	visits = 17,
	n = 48,
	r = 5760,
	c = 5184,
	way = { { l = 250, k = "fuel", eta = 84 } },
})
scenes.fuelMissing = fuel({ missing = "bay", count = {}, types = {} })
scenes.parkingMissing = parking("meter")
local function driveThru(missing)
	return company("DriveThruController", function(C, ctx)
		local ClientState = ctx.load("src/client/ClientState")
		local s = ClientState.get()
		s.drive = {
			missing = missing,
			off = false,
			queue = 3,
			menu = if missing then 1 else 6,
			full = 4,
			n = 48,
			r = 1250,
		}
		ClientState.set(s)
		C.open()
	end)
end
scenes.drive = driveThru(nil)
scenes.driveMissing = driveThru("exit")
-- Painel das máquinas: uma vendendo, uma vazia, uma desligada.
local function machine(pid, item, num, status, level, cap, slots, n, extra)
	local day = { n = n, r = n * 6, c = n * 3 }
	local m = {
		pid = pid,
		item = item,
		num = num,
		status = status,
		level = level,
		cap = cap,
		seconds = 8,
		rate = 2.4,
		slots = slots,
		ask = false,
		upgrade = 720,
		today = day,
		week = { n = n * 4, r = n * 24, c = n * 12 },
		total = { n = n * 9, r = n * 54, c = n * 27 },
		days = { { d = os.time() // 86400, n = n, r = n * 6, c = n * 3 } },
	}
	for k, v in extra or {} do
		m[k] = v
	end
	return m
end
local function machines(tab, prepare)
	return company("MachineController", function(C, ctx)
		local ClientState = ctx.load("src/client/ClientState")
		local s = ClientState.get()
		s.machines = {
			machine("p1", "vending_machine", 1, "on", 2, 18, {
				{ p = "soda_can", u = 14 },
				{ p = "soda_can", u = 3, f = "soda_can" },
				{ u = 0, f = "soda_can" },
				{ u = 0 },
			}, 96, { by = 1 }),
			machine("p2", "vending_machine", 2, "empty", 1, 12, {
				{ u = 0 },
				{ u = 0 },
				{ u = 0 },
				{ u = 0 },
			}, 0),
			machine("p3", "vending_coffee", 1, "on", 5, 80, {
				{ p = "espresso", u = 40 },
				{ p = "cappuccino", u = 22 },
			}, 140, { upgrade = nil }),
			machine(
				"p4",
				"vending_toys",
				1,
				"off",
				1,
				6,
				{ { u = 0 }, { u = 0 }, { u = 0 }, { u = 0 } },
				3
			),
			machine(
				"p5",
				"vending_chocolate",
				1,
				"blocked",
				1,
				12,
				{ { u = 0 }, { u = 0 }, { u = 0 }, { u = 0 } },
				20
			),
			machine("p6", "foosball", 1, "on", 2, 0, {}, 34, { price = 2, seconds = 32 }),
			machine("p7", "massage_chair", 1, "on", 1, 0, {}, 12, { price = 8, seconds = 40 }),
		}
		ClientState.set(s)
		C.open(tab)
		if prepare then
			prepare(C, ctx)
		end
	end)
end
local function recipe(tab)
	return company("RecipeMenuController", function(C, ctx)
		local ClientState = ctx.load("src/client/ClientState")
		local s = ClientState.get()
		s.store.stations = {
			{
				pid = "a1",
				menu = "acai",
				off = { "acai_150", "cream_special", "gummies" },
				stock = {
					acai = 6200,
					cream = 1400,
					cup_300 = 80,
					cup_500 = 62,
					cup_700 = 0,
					cream_strawberry = 2400,
					cream_choco = 300,
					granola = 1500,
					banana = 60,
					hazelnut = 500,
				},
			},
		}
		ClientState.set(s)
		C.open("a1", tab)
	end)
end
scenes.recipeMenu = recipe("menu")
scenes.recipeStock = recipe("stock")
local function oven(tab)
	return company("OvenController", function(C, ctx)
		local ClientState = ctx.load("src/client/ClientState")
		local s = ClientState.get()
		s.store.staff = { baker = 0 }
		s.ovens = {
			{
				pid = "f1",
				item = "oven_industrial",
				num = 1,
				off = { "bake_cookie" },
				stock = {
					bk_flour = 9000,
					bk_yeast = 300,
					bk_butter = 2100,
					bk_egg = 30,
					bk_sugar = 900,
					cheese = 60,
				},
				jobs = {
					{ r = "bake_roll", ends = 0, seconds = 45, ready = true },
					{ r = "croissant", ends = 32, seconds = 70, ready = false },
				},
				have = { bake_roll = 38, croissant = 12 },
				homes = { bake_roll = true },
			},
		}
		s.baked = { n = { bake_roll = 240, croissant = 36 }, lost = { bake_roll = 9 } }
		ClientState.set(s)
		C.open("f1", tab)
	end)
end
scenes.oven = oven("bake")
scenes.ovenStock = oven("stock")
scenes.machine = machines("p1")
scenes.machinePlay = machines("p6")
scenes.machineMax = machines("p3")
scenes.machineList = machines(nil)
scenes.machinePick = machines("p1", function(_, ctx)
	ctx.press("Pick4")
end)
scenes.financePoint = company("HudController", function(C, ctx)
	C.press("finance")
	ctx.press("Col9")
end)
scenes.supplyPickup = company("SupplyController", function(C)
	C.openPickup()
end)
-- Construir e Expandir: sem a câmera aérea, só a interface.
local function edit(controller, prepare)
	local scene = company(controller, prepare)
	return function(ctx)
		noCamera(ctx)
		scene(ctx)
	end
end
scenes.build = edit("BuildController", function(_, ctx)
	ctx.load("src/client/Mode").set("build")
end)
-- Níveis, modos e variações do catálogo: cada cena aperta uma sequência.
local function catalogScene(presses)
	return edit("BuildController", function(_, ctx)
		ctx.load("src/client/Mode").set("build")
		for _, name in presses do
			ctx.press(name)
			ctx.wait(0.2)
		end
	end)
end
scenes.buildSub = catalogScene({ "Main_decor" })
scenes.buildSegment = catalogScene({ "Main_functional", "Chip2" })
scenes.buildSigns = catalogScene({ "Main_signs", "Chip2", "Next" })
scenes.buildFilter = catalogScene({ "Filter", "Seg_cafe", "Seg_supermarket", "Order_cheap" })
scenes.buildSearch = edit("BuildController", function(_, ctx)
	ctx.load("src/client/Mode").set("build")
	ctx.type("Search", "banco")
	ctx.wait(0.3)
end)
scenes.buildFitting = edit("BuildController", function(_, ctx)
	ctx.load("src/client/Mode").set("build")
	ctx.type("Search", "provador")
	ctx.wait(0.3)
end)
scenes.buildFolder = catalogScene({ "Main_favorites", "Chip4" })
scenes.buildFolderName = catalogScene({ "Main_favorites", "Chip2" })
scenes.buildSheet = catalogScene({ "Main_functional", "Info" })
scenes.buildFold = catalogScene({ "Fold" })
scenes.buildFinish = edit("BuildController", function(_, ctx)
	ctx.load("src/client/Mode").set("build")
	ctx.press("Material")
end)
local function access(single)
	return company("AccessController", function(_, ctx)
		local list = {
			{ pid = "a", item = "shelf", reason = "blocked", role = "customer", stop = true },
			{ pid = "b", item = "fridge_drinks", reason = "path", role = "customer", stop = true },
			{
				pid = "c",
				item = "parking_spot",
				reason = "maneuver",
				role = "vehicle",
				stop = true,
			},
			{ pid = "d", item = "stairs", reason = "steps", role = "steps", stop = false },
			{ pid = "e", item = "checkout", reason = "blocked", role = "operator", stop = false },
		}
		ctx.remote("AccessSync").OnClientEvent:Fire(list, 9)
		ctx.press("Problems")
		if single then
			ctx.press("Row")
		end
	end)
end
scenes.access = access(false)
scenes.accessCard = access(true)
scenes.expand = edit("ExpandController", function(_, ctx)
	ctx.load("src/client/Mode").set("expand")
end)
scenes.expandFloor = edit("ExpandController", function(_, ctx)
	ctx.load("src/client/Mode").set("expand")
	ctx.press("BuyFloor")
end)
scenes.expandPass = edit("ExpandController", function(_, ctx)
	ctx.load("src/client/Mode").set("expand")
	ctx.press("Buy")
end)
scenes.supply = company("SupplyController", function(C)
	C.toggle()
end)
-- Fornecedor com caderno, carrinho e pedidos de exemplo.
local function supply(prepare)
	return company("SupplyController", function(C, ctx)
		ctx.remote("SupplySync").OnClientEvent:Fire({
			no = 451,
			fav = { rice_bag = true },
			got = { "soda_can", "pasta" },
			sold = { rice_bag = 42, soda_can = 130 },
			lists = { { n = "Reposição da semana", l = { { p = "pasta", u = 30 } } } },
			last = { { p = "soda_can", u = 50 } },
			view = { f = {} },
		})
		local store = ctx.load("src/client/Supply/SupplyStore")
		for id, units in { rice_bag = 17, soda_can = 100, pasta = 50, cookies = 5 } do
			store.setUnits(id, units)
		end
		C.toggle()
		prepare(ctx, store)
	end)
end
scenes.supplyCart = supply(function(ctx)
	ctx.press("cart")
	ctx.press("How")
end)
scenes.supplySheet = supply(function(ctx)
	ctx.press("Open")
end)
local function waiting(ctx)
	local state = ctx.load("src/client/ClientState").get()
	state.shop.orders = { { o = 452, l = { { p = "rice_bag", u = 17, g = 0, c = 12 } } } }
	state.shop.pending = {
		{ lot = "a", p = "soda_can", b = 9, u = 100, eta = 120, s = 300, o = 451 },
		{ lot = "b", p = "pasta", b = 1, eta = 30, s = 300 },
	}
	state.vehicle.spawned = true
	return state
end
scenes.supplyOrders = supply(function(ctx)
	waiting(ctx)
	ctx.press("orders")
end)
scenes.supplyFleet = supply(function(ctx)
	ctx.press("fleet")
end)
scenes.guide = company("OrderGuideController", function(C, ctx)
	waiting(ctx)
	C.begin()
end)
scenes.map = company("MapController", function(C)
	C.toggle()
end)

-- Carrinho guardado: volta ao entrar, e o Modo de teste tem o dele.
scenes.supplyCartBack = company("SupplyController", function(C, ctx)
	local store = ctx.load("src/client/Supply/SupplyStore")
	local function sync(units, test)
		ctx.remote("SupplySync").OnClientEvent:Fire({
			no = 1,
			fav = {},
			got = {},
			sold = {},
			lists = {},
			last = {},
			cart = if units then { { p = "soda_can", u = units } } else {},
			test = test,
		})
	end
	sync(5, false)
	assert(store.units("soda_can") == 5, "carrinho volta ao entrar")
	store.setUnits("soda_can", 8)
	sync(5, false)
	assert(store.units("soda_can") == 8, "aviso comum não desfaz a mudança")
	sync(nil, true)
	assert(#store.cart() == 0, "Modo de teste começa com o carrinho dele")
	sync(8, false)
	assert(store.units("soda_can") == 8, "carrinho real volta ao sair do teste")
	C.toggle()
	ctx.press("cart")
end)

-- Lista em uso: categoria, ordem, filtro, quantidade e adicionar.
scenes.supplyUse = company("SupplyController", function(C, ctx)
	C.toggle()
	local store = ctx.load("src/client/Supply/SupplyStore")
	for _, name in
		{
			"Node_market.drinks",
			"Node_market.drinks.soda",
			"Sort",
			"Sort_cheap",
			"Filter_afford",
			"Quick50",
			"More",
			"Add",
		}
	do
		ctx.press(name)
		ctx.wait(0.1)
	end
	local line = store.cart()[1]
	assert(line and line.u == 51, "50 + 1 unidades no carrinho")
	ctx.type("Search", "guarana")
	ctx.wait(0.5)
end)

return scenes
