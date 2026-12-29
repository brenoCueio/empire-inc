--!strict
--[[
	EventService: eventos sazonais no servidor (V50, P3).

	Liga e desliga sozinho pela data. O enfeite aparece só na praça pública
	(EventDecor), para todos, pela data real; progresso e resgate são por
	jogador (no Modo de teste, seguem a data simulada).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Events = require(ReplicatedStorage.Shared.Config.Events)
local Rewards = require(ReplicatedStorage.Shared.Config.Rewards)
local CalendarLogic = require(ReplicatedStorage.Shared.Logic.CalendarLogic)
local EventLogic = require(ReplicatedStorage.Shared.Logic.EventLogic)
local RewardLogic = require(ReplicatedStorage.Shared.Logic.RewardLogic)
local ShopLogic = require(ReplicatedStorage.Shared.Logic.ShopLogic)
local EventDecor = require(script.Parent.Parent.World.EventDecor)
local DataService = require(script.Parent.DataService)
local LiveOpsService = require(script.Parent.LiveOpsService)
local NetService = require(script.Parent.NetService)
local RewardService = require(script.Parent.RewardService)
local SecurityService = require(script.Parent.SecurityService)
local ShopService = require(script.Parent.ShopService)
local StateService = require(script.Parent.StateService)

local EventService = {}

local TICK = 2
local shown: string? = nil -- janela enfeitando a praça

function EventService.windowFor(player: Player): EventLogic.Window?
	return EventLogic.current(Events, LiveOpsService.doc(), RewardService.today(player))
end

-- Enfeite da praça segue a data real, igual para todos.
function EventService.refreshWorld()
	local today = CalendarLogic.dayNumber(os.time(), Rewards.UTC_OFFSET_HOURS)
	local window = EventLogic.current(Events, LiveOpsService.doc(), today)
	local key = window and window.key
	if key == shown then
		return
	end
	shown = key
	Workspace:SetAttribute("Event", if window then window.event.id else nil)
	EventDecor.show(window and window.event)
end

local ready: { [Player]: number } = {}

function EventService.tick(player: Player)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	local window = EventService.windowFor(player)
	local state = RewardService.state(profile)
	local changed = EventLogic.sync(state, window, profile.shop.stats)
	ShopService.setEvent(
		profile,
		if window then { pct = window.event.boost, hot = window.event.hot } else nil
	)
	local n = EventLogic.ready(state, window, profile.shop.stats)
	if changed or n ~= ready[player] then
		ready[player] = n
		StateService.markDirty(player)
		RewardService.push(player)
	end
end

function EventService.claim(player: Player, what: string): string?
	local profile = DataService.getProfile(player)
	if not profile then
		return "ended"
	end
	local window = EventService.windowFor(player)
	local state = RewardService.state(profile)
	EventLogic.sync(state, window, profile.shop.stats)
	local err = EventLogic.blocked(state, window, profile.shop.stats, what)
	if err or not window then
		return err or "ended"
	end
	local mission = EventLogic.mission(window.event, what)
	local reward = if mission then mission.reward else window.event.gift
	state.ev.got[what] = true
	RewardService.grant(player, "event", { reward }, `event_{player.UserId}_{window.key}_{what}`)
	return nil
end

-- Aba Eventos do painel do presente.
local function view(player: Player, profile: any, out: any)
	local doc, today = LiveOpsService.doc(), RewardService.today(player)
	local window = EventLogic.current(Events, doc, today)
	local state = RewardService.state(profile)
	local stats = profile.shop.stats
	EventLogic.sync(state, window, stats)
	local level = ShopLogic.levelOf(profile)
	local function preview(reward: any): any
		return RewardLogic.resolve(reward, 0, level, Rewards)
	end
	out.upcoming = {}
	for _, w in EventLogic.upcoming(Events, doc, today, Events.UPCOMING) do
		table.insert(out.upcoming, {
			id = w.event.id,
			from = CalendarLogic.toDate(w.start),
			to = CalendarLogic.toDate(w.finish),
		})
	end
	if not window then
		return
	end
	local missions = {}
	for _, m in window.event.missions do
		table.insert(missions, {
			id = m.id,
			stat = m.stat,
			target = m.target,
			n = EventLogic.progress(state.ev, stats, m),
			got = state.ev.got[m.id] == true,
			g = preview(m.reward),
		})
	end
	out.event = {
		id = window.event.id,
		left = window.finish - today,
		to = CalendarLogic.toDate(window.finish),
		boost = window.event.boost,
		gift = preview(window.event.gift),
		got = state.ev.got.gift == true,
		missions = missions,
	}
end

function EventService.init()
	RewardService.addView(view)
	StateService.addProvider(function(player: Player, state: any)
		local window = EventService.windowFor(player)
		if window then
			state.event = { id = window.event.id, ready = ready[player] or 0 }
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		ready[player] = nil
	end)
end

function EventService.start()
	SecurityService.listen("ClaimEvent", {
		capacity = 4,
		perSecond = 1,
		validate = function(what: any, ...)
			return select("#", ...) == 0 and type(what) == "string" and #what <= 16
		end,
	}, function(player: Player, what: string)
		local err = EventService.claim(player, what)
		if err then
			NetService.get("Notify"):FireClient(player, `notify.event.{err}`)
		end
	end)
	LiveOpsService.onChanged(EventService.refreshWorld)
	while true do
		local ok, err = pcall(EventService.refreshWorld)
		if not ok then
			warn(`[Events] praça: {err}`)
		end
		for _, player in Players:GetPlayers() do
			local fine, why = pcall(EventService.tick, player)
			if not fine then
				warn(`[Events] {player.UserId}: {why}`)
			end
		end
		task.wait(TICK)
	end
end

return EventService
