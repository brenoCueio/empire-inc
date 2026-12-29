--!strict
--[[
	RewardService: calendário mensal e sequência de 7 dias (V50, P1).

	O dia vem do relógio do servidor (os.time) no fuso único de
	Config/Rewards. O cliente só pede "resgatar o calendário" ou "resgatar a
	sequência"; qual dia, qual prêmio e quanto vale são decididos aqui.

	Resgate: RewardLogic marca o dia e a entrega acontece no mesmo passo, sem
	espera no meio, então o salvamento grava os dois ou nenhum. Dinheiro
	passa pelo EconomyService com id estável. O que não cabe (inventário ou
	depósito cheio, sem doca) fica em `pend` e entra sozinho quando couber.

	Simulação de data: só no Modo de teste (perfil de teste, nunca salvo) e
	nunca em produção.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Environment = require(ReplicatedStorage.Shared.Config.Environment)
local Events = require(ReplicatedStorage.Shared.Config.Events)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local Rewards = require(ReplicatedStorage.Shared.Config.Rewards)
local CalendarLogic = require(ReplicatedStorage.Shared.Logic.CalendarLogic)
local EventLogic = require(ReplicatedStorage.Shared.Logic.EventLogic)
local GemLogic = require(ReplicatedStorage.Shared.Logic.GemLogic)
local RewardLogic = require(ReplicatedStorage.Shared.Logic.RewardLogic)
local ShopLogic = require(ReplicatedStorage.Shared.Logic.ShopLogic)
local StockLogic = require(ReplicatedStorage.Shared.Logic.StockLogic)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local LiveOpsService = require(script.Parent.LiveOpsService)
local NetService = require(script.Parent.NetService)
local SecurityService = require(script.Parent.SecurityService)
local ShopService = require(script.Parent.ShopService)
local StateService = require(script.Parent.StateService)
local StatsService = require(script.Parent.StatsService)

local RewardService = {}

local PEND_EVERY = 10 -- segundos entre tentativas de entregar o pendente
local SAVE_DELAY = 2 -- junta dois resgates seguidos num salvamento

-- Dias somados ao relógio, só no Modo de teste.
local shift: { [Player]: number } = {}
local saving: { [Player]: boolean } = {}
local pendAt: { [Player]: number } = {}

local function notify(player: Player, key: string, params: { [string]: any }?)
	NetService.get("Notify"):FireClient(player, key, params)
end

function RewardService.now(player: Player): number
	local days = if DataService.inSandbox(player) then shift[player] or 0 else 0
	return os.time() + days * CalendarLogic.DAY
end

function RewardService.today(player: Player): number
	return CalendarLogic.dayNumber(RewardService.now(player), Rewards.UTC_OFFSET_HOURS)
end

local function stateOf(profile: any): any
	profile.rewards = profile.rewards or RewardLogic.new()
	return profile.rewards
end
RewardService.state = stateOf

-- Outros serviços completam os dados do painel do presente (eventos).
local views: { (Player, any, any) -> () } = {}
function RewardService.addView(fn: (Player, any, any) -> ())
	table.insert(views, fn)
end

-- Entrega um prêmio. false = não coube agora (fica pendente).
-- `by` é quem autorizou (código, campanha ou administrador), para diamantes.
local function deliver(
	player: Player,
	profile: any,
	g: RewardLogic.Grant,
	source: string?,
	by: string?
): boolean
	local state = stateOf(profile)
	if g.kind == "cash" then
		local ok, err = EconomyService.transact(player, {
			id = g.tx,
			to = "personal",
			amount = g.a :: number,
			reason = "reward.cash",
			category = "income",
		})
		return ok or err == "duplicate"
	elseif g.kind == "gems" then
		local ok, err = GemLogic.grant(profile, {
			id = g.tx or "",
			s = source or "",
			n = g.n or 0,
			by = by or "",
			t = os.time(),
		})
		if not ok and err ~= "duplicate" then
			warn(`[Rewards] diamantes recusados para {player.UserId}: {err}`)
		end
		return true -- nunca fica pendente: ou entrou agora, ou foi recusado
	elseif g.kind == "item" then
		return RewardLogic.invAdd(state, g.id :: string, g.n or 1, Rewards)
	elseif g.kind == "goods" then
		local shop = profile.shop
		local fits = StockLogic.validateOrder(
			shop,
			profile.estate.layout,
			g.id,
			g.n,
			math.huge,
			math.huge,
			Products
		)
		if not fits then
			return false
		end
		local id = g.id :: string
		shop.dock[id] = (shop.dock[id] or 0) + (g.n :: number)
		ShopService.refresh(player)
		return true
	elseif g.kind == "delivery" then
		if state.free + (g.n :: number) > Rewards.FREE_DELIVERIES_MAX then
			return false
		end
		state.free += g.n
		return true
	elseif g.kind == "boost" then
		RewardLogic.addBoost(state, g.pct :: number, g.sec :: number, Rewards)
		return true
	end
	return true -- tipo desconhecido (config antiga): descarta sem travar a fila
end

local function saveSoon(player: Player)
	if saving[player] or DataService.inSandbox(player) then
		return
	end
	saving[player] = true
	task.delay(SAVE_DELAY, function()
		saving[player] = nil
		-- Falhou: prêmio e marca continuam juntos na memória e o autosave
		-- tenta de novo.
		if DataService.getProfile(player) and not DataService.saveNow(player.UserId) then
			warn(`[Rewards] salvar resgate de {player.UserId}: o autosave tenta de novo`)
		end
	end)
end

-- Tudo o que o painel do presente mostra.
function RewardService.view(player: Player): any?
	local profile = DataService.getProfile(player)
	if not profile then
		return nil
	end
	local state = stateOf(profile)
	local now = RewardService.now(player)
	local today = RewardService.today(player)
	RewardLogic.visit(state, today)
	local level = ShopLogic.levelOf(profile)
	local date = CalendarLogic.toDate(today)
	local s = state.streak
	local cycle = RewardLogic.cycleIndex(state)
	local week = {}
	for position = 1, 7 do
		week[position] = RewardLogic.streakGrants(position, cycle, level, Rewards)
	end
	local history = {}
	for i = #state.hist, math.max(1, #state.hist - 19), -1 do
		table.insert(history, state.hist[i])
	end
	local out: any = {
		date = date,
		first = CalendarLogic.weekday(CalendarLogic.fromDate(date.y, date.m, 1)),
		next = CalendarLogic.untilNext(now, Rewards.UTC_OFFSET_HOURS),
		days = RewardLogic.month(
			state,
			today,
			CalendarLogic.dayNumber(profile.createdAt, Rewards.UTC_OFFSET_HOURS),
			level,
			Rewards,
			LiveOpsService.doc().calendar
		),
		daily = RewardLogic.canClaimDaily(state, today),
		streak = {
			count = s.count,
			best = s.best,
			cycles = s.cycles,
			ready = RewardLogic.canClaimStreak(state, today),
			week = week,
		},
		pend = table.clone(state.pend),
		history = history,
	}
	for _, fn in views do
		fn(player, profile, out)
	end
	return out
end

function RewardService.push(player: Player)
	local view = RewardService.view(player)
	if view then
		NetService.get("RewardsSync"):FireClient(player, view)
	end
end

-- Entrega (ou reserva) o que já foi marcado como resgatado no perfil.
local function handOut(
	player: Player,
	profile: any,
	source: string,
	grants: { RewardLogic.Grant },
	by: string?
)
	local waiting = false
	for _, g in grants do
		if not deliver(player, profile, g, source, by) then
			table.insert(stateOf(profile).pend, g)
			waiting = true
		end
	end
	NetService.get("RewardGranted"):FireClient(player, source, grants)
	if not DataService.inSandbox(player) then
		StatsService.granted(source, grants)
	end
	if waiting then
		notify(player, "notify.reward.pending")
	end
	StateService.markDirty(player)
	RewardService.push(player)
	saveSoon(player)
end

-- Resgata o dia de hoje. Devolve o que foi entregue (nil = recusado).
function RewardService.claim(player: Player, source: "daily" | "streak"): { RewardLogic.Grant }?
	local profile = DataService.getProfile(player)
	if not profile then
		return nil
	end
	local state = stateOf(profile)
	local today = RewardService.today(player)
	RewardLogic.visit(state, today)
	local grants, err = RewardLogic.claim(
		state,
		source,
		player.UserId,
		today,
		RewardService.now(player),
		ShopLogic.levelOf(profile),
		Rewards,
		LiveOpsService.doc().calendar
	)
	if not grants then
		notify(player, `notify.reward.{err}`)
		return nil
	end
	handOut(player, profile, source, grants)
	return grants
end

-- Evento, código, campanha ou envio. Quem chama já marcou o resgate no
-- mesmo passo e garante que `tx` é único por resgate.
function RewardService.grant(
	player: Player,
	source: string,
	rewards: { any },
	tx: string,
	by: string?
): { RewardLogic.Grant }
	local profile = DataService.getProfile(player)
	if not profile then
		return {}
	end
	local grants = RewardLogic.give(
		stateOf(profile),
		source,
		rewards,
		tx,
		RewardService.today(player),
		RewardService.now(player),
		ShopLogic.levelOf(profile),
		Rewards
	)
	handOut(player, profile, source, grants, by)
	return grants
end

-- Tenta entregar o que ficou pendente. Devolve quantos entraram.
function RewardService.deliverPending(player: Player): number
	local profile = DataService.getProfile(player)
	local state = profile and profile.rewards
	if not state or #state.pend == 0 then
		return 0
	end
	local left, done = {}, 0
	for _, g in state.pend do
		if deliver(player, profile, g) then
			done += 1
		else
			table.insert(left, g)
		end
	end
	if done > 0 then
		state.pend = left
		notify(player, "notify.reward.delivered", { n = done })
		StateService.markDirty(player)
	end
	return done
end

-- Um passo por jogador: virada do dia, impulso e pendências.
function RewardService.tick(player: Player, dt: number)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	if shift[player] and not DataService.inSandbox(player) then
		shift[player] = nil -- saiu do Modo de teste: volta à data real
	end
	local state = stateOf(profile)
	if RewardLogic.visit(state, RewardService.today(player)) then
		if not DataService.inSandbox(player) then
			StatsService.visit(profile.createdAt)
		end
		StateService.markDirty(player)
		RewardService.push(player)
	end
	if state.boost and profile.shop.open and RewardLogic.tickBoost(state, dt) then
		notify(player, "notify.reward.boostEnded")
		StateService.markDirty(player)
	end
	if #state.pend > 0 and os.clock() - (pendAt[player] or 0) >= PEND_EVERY then
		pendAt[player] = os.clock()
		RewardService.deliverPending(player)
	end
end

-- ------------------------------------------------------------------ testes

-- Simulações do Modo de teste (DevCommand "reward"). Recusa fora dele: o
-- perfil verdadeiro nunca vê uma data simulada.
RewardService.SIMS = 12

function RewardService.devSim(player: Player, action: number)
	if
		not Environment.devToolsAllowed(DataService.environment)
		or not DataService.inSandbox(player)
	then
		notify(player, "notify.dev.sceneSandbox")
		return
	end
	local profile = DataService.getProfile(player)
	local state = stateOf(profile)
	local today = RewardService.today(player)
	local date = CalendarLogic.toDate(today)
	local function goTo(day: number)
		shift[player] = (shift[player] or 0) + day - today
	end
	if action == 1 then
		goTo(today + 1)
	elseif action == 2 then
		goTo(today + 7)
	elseif action == 3 then -- primeiro dia do mês que vem
		goTo(today + CalendarLogic.daysInMonth(date.y, date.m) - date.d + 1)
	elseif action == 4 then -- último dia deste mês
		goTo(today + CalendarLogic.daysInMonth(date.y, date.m) - date.d)
	elseif action == 5 then -- 29 de fevereiro do próximo ano bissexto
		local y = date.y
		while not CalendarLogic.isLeap(y) or CalendarLogic.fromDate(y, 2, 29) <= today do
			y += 1
		end
		goTo(CalendarLogic.fromDate(y, 2, 29))
	elseif action == 6 then -- falta dois dias: perde a sequência
		goTo(today + 3)
	elseif action == 7 then -- seis dias seguidos feitos: hoje é o 7º
		local s = state.streak
		s.count, s.run, s.visit = 6, math.max(6, s.run or 0), today
		goTo(today + 1)
	elseif action == 8 then -- resgate repetido: só o primeiro vale
		local paid = 0
		for _ = 1, 5 do
			if RewardService.claim(player, "daily") then
				paid += 1
			end
		end
		notify(player, "notify.dev.rewardDup", { n = paid })
	elseif action == 9 then -- inventário cheio
		RewardLogic.invAdd(
			state,
			"plant",
			math.max(0, Rewards.INVENTORY_MAX - RewardLogic.invTotal(state)),
			Rewards,
			true
		)
	elseif action == 11 then -- primeiro dia do próximo evento
		local nextOne = EventLogic.upcoming(Events, LiveOpsService.doc(), today, 1)[1]
		if nextOne then
			goTo(nextOne.start)
		end
	elseif action == 12 then -- missões do evento cumpridas
		if state.ev then
			state.ev.base = { units = -1e6, sales = -1e6, customers = -1e6 }
		end
	else
		-- Volta à data real com o calendário zerado (o tempo só anda para a
		-- frente; sem zerar, os dias futuros já resgatados travariam hoje).
		shift[player] = nil
		profile.rewards = RewardLogic.new()
	end
	RewardLogic.visit(stateOf(profile), RewardService.today(player))
	local now = CalendarLogic.toDate(RewardService.today(player))
	notify(player, "notify.dev.rewardDate", { date = CalendarLogic.key(now) })
	StateService.markDirty(player)
	RewardService.push(player)
end

-- ------------------------------------------------------------------ início

function RewardService.init()
	StateService.addProvider(function(player: Player, state: any)
		local profile = DataService.getProfile(player)
		local r = profile and profile.rewards
		if not r then
			return
		end
		state.rewards = {
			ready = RewardLogic.ready(r, RewardService.today(player)),
			inv = table.clone(r.inv),
			pend = #r.pend,
			free = r.free,
			boost = if r.boost then table.clone(r.boost) else nil,
		}
	end)
	Players.PlayerRemoving:Connect(function(player)
		shift[player] = nil
		saving[player] = nil
		pendAt[player] = nil
	end)
end

function RewardService.start()
	SecurityService.listen("ClaimReward", {
		capacity = 4,
		perSecond = 1,
		validate = function(source: any, ...)
			return select("#", ...) == 0 and (source == "daily" or source == "streak")
		end,
	}, function(player: Player, source: "daily" | "streak")
		RewardService.claim(player, source)
	end)
	SecurityService.listen("RequestRewards", {
		capacity = 4,
		perSecond = 1,
		validate = function(...)
			return select("#", ...) == 0
		end,
	}, RewardService.push)
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(1)
			local now = os.clock()
			local dt = now - last
			last = now
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(RewardService.tick, player, dt)
				if not ok then
					warn(`[Rewards] {player.UserId}: {err}`)
				end
			end
		end
	end)
end

return RewardService
