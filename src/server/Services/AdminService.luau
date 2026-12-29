--!strict
--[[
	AdminService: painel administrativo (V50, P4).

	Só contas de Config/Admins, só em DEV e TESTE: na produção ninguém entra
	até o Breno autorizar (Environment.devToolsAllowedFor). Cada pedido é
	conferido e remontado pelo AdminLogic, e registrado ANTES de valer: sem
	registro, nada muda.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Admins = require(ReplicatedStorage.Shared.Config.Admins)
local Environment = require(ReplicatedStorage.Shared.Config.Environment)
local Events = require(ReplicatedStorage.Shared.Config.Events)
local Rewards = require(ReplicatedStorage.Shared.Config.Rewards)
local AdminLogic = require(ReplicatedStorage.Shared.Logic.AdminLogic)
local CalendarLogic = require(ReplicatedStorage.Shared.Logic.CalendarLogic)
local EventLogic = require(ReplicatedStorage.Shared.Logic.EventLogic)
local DataService = require(script.Parent.DataService)
local LiveOpsService = require(script.Parent.LiveOpsService)
local MailService = require(script.Parent.MailService)
local NetService = require(script.Parent.NetService)
local SecurityService = require(script.Parent.SecurityService)
local StateService = require(script.Parent.StateService)
local StatsService = require(script.Parent.StatsService)

local AdminService = {}

local LOG_KEY = "log"
local LOG_MAX = 200
local LOG_SHOWN = 60
local STATS_DAYS = 14
local COUNT_CACHE = 60

local busy: { [Player]: boolean } = {}
local counts: { [string]: { at: number, n: number } } = {}

function AdminService.allowed(player: Player): boolean
	return Environment.devToolsAllowedFor(
		DataService.environment,
		RunService:IsStudio(),
		player.UserId,
		Admins
	)
end

local function today(): number
	return CalendarLogic.dayNumber(os.time(), Rewards.UTC_OFFSET_HOURS)
end

local function log(player: Player, action: string, text: string): boolean
	return (
		LiveOpsService.store():update(LOG_KEY, function(old: any)
			local list = if type(old) == "table" then old else {}
			table.insert(list, { t = os.time(), by = player.UserId, a = action, p = text })
			while #list > LOG_MAX do
				table.remove(list, 1)
			end
			return list
		end)
	)
end

-- Executa um pedido. Devolve o erro (nil = feito).
function AdminService.run(player: Player, action: string, payload: any): string?
	if not AdminService.allowed(player) then
		return "action"
	end
	local by = tostring(player.UserId)
	local send, change, err
	if action == "send" then
		send, err = AdminLogic.send(payload)
	else
		change, err = AdminLogic.change(action, payload, {
			today = today(),
			now = os.time(),
			by = by,
			id = HttpService:GenerateGUID(false),
		})
	end
	if err then
		return err
	end
	if not log(player, action, AdminLogic.summary(payload)) then
		return "tryLater"
	end
	if send then
		local status = MailService.send(send.userId, {
			id = HttpService:GenerateGUID(false),
			r = send.rewards,
			m = send.message,
			by = by,
			t = os.time(),
		})
		err = if status == "ok" then nil elseif status == "full" then "limit" else "tryLater"
	elseif change then
		local ok = LiveOpsService.update(function(doc)
			err = change(doc)
			AdminLogic.prune(doc, today())
		end)
		err = if ok then err else "tryLater"
	end
	if err then
		log(player, action .. ".failed", err)
	end
	return err
end

local function countOf(code: string): number
	local c = counts[code]
	if not c or os.clock() - c.at > COUNT_CACHE then
		local ok, data = LiveOpsService.store():get(`code_{code}`)
		c = {
			at = os.clock(),
			n = if ok and type(data) == "table" and type(data.n) == "number" then data.n else 0,
		}
		counts[code] = c
	end
	return c.n
end

local TABS: { [string]: (out: any) -> () } = {
	calendar = function(out)
		out.calendar = LiveOpsService.doc().calendar
	end,
	events = function(out)
		local doc = LiveOpsService.doc()
		out.events = {}
		-- Inclui os desligados, para poder ligar de novo.
		local all = EventLogic.windows(Events, { events = doc.events, off = {} }, today())
		table.sort(all, function(a, b)
			return if a.start ~= b.start then a.start < b.start else a.key < b.key
		end)
		for i = 1, math.min(#all, 14) do
			local w = all[i]
			table.insert(out.events, {
				key = w.key,
				id = w.event.id,
				from = CalendarLogic.key(CalendarLogic.toDate(w.start)),
				to = CalendarLogic.key(CalendarLogic.toDate(w.finish)),
				on = not doc.off[w.key],
				extra = doc.events[w.key] ~= nil,
			})
		end
	end,
	codes = function(out)
		out.codes = {}
		for key, c in LiveOpsService.doc().codes do
			local row = table.clone(c)
			row.code = key
			row.used = if c.max > 0 then countOf(key) else nil
			table.insert(out.codes, row)
		end
		table.sort(out.codes, function(a, b)
			return a.t > b.t
		end)
	end,
	campaigns = function(out)
		out.campaigns = {}
		for id, c in LiveOpsService.doc().campaigns do
			local row = table.clone(c)
			row.id = id
			table.insert(out.campaigns, row)
		end
		table.sort(out.campaigns, function(a, b)
			return a.t > b.t
		end)
	end,
	send = function(out)
		out.players = {}
		for _, p in Players:GetPlayers() do
			table.insert(out.players, { id = p.UserId, name = p.DisplayName })
		end
	end,
	log = function(out)
		local ok, list = LiveOpsService.store():get(LOG_KEY)
		out.log = {}
		if ok and type(list) == "table" then
			for i = #list, math.max(1, #list - LOG_SHOWN + 1), -1 do
				table.insert(out.log, list[i])
			end
		end
	end,
	stats = function(out)
		StatsService.flush()
		out.stats = StatsService.read(STATS_DAYS)
	end,
}

function AdminService.push(player: Player, tab: string)
	if AdminService.allowed(player) and TABS[tab] then
		local out: any = {
			tab = tab,
			today = CalendarLogic.key(CalendarLogic.toDate(today())),
			loaded = LiveOpsService.isLoaded(),
		}
		TABS[tab](out)
		NetService.get("AdminSync"):FireClient(player, out)
	end
end

function AdminService.init()
	StateService.addProvider(function(player: Player, state: any)
		state.admin = AdminService.allowed(player) or nil
	end)
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
	end)
end

function AdminService.start()
	-- Um pedido por vez por administrador; os demais esperam o próximo toque.
	local function guarded(player: Player, fn: () -> ())
		if busy[player] or not AdminService.allowed(player) then
			return
		end
		busy[player] = true
		local ok, err = pcall(fn)
		busy[player] = nil
		if not ok then
			warn(`[Admin] {player.UserId}: {err}`)
		end
	end
	SecurityService.listen("AdminRequest", {
		capacity = 6,
		perSecond = 2,
		validate = function(tab: any, ...)
			return select("#", ...) == 0 and type(tab) == "string" and TABS[tab] ~= nil
		end,
	}, function(player: Player, tab: string)
		guarded(player, function()
			AdminService.push(player, tab)
		end)
	end)
	SecurityService.listen("AdminAction", {
		capacity = 3,
		perSecond = 0.5,
		validate = function(action: any, payload: any, tab: any, ...)
			return select("#", ...) == 0
				and type(action) == "string"
				and #action <= 24
				and type(payload) == "table"
				and type(tab) == "string"
				and TABS[tab] ~= nil
		end,
	}, function(player: Player, action: string, payload: any, tab: string)
		guarded(player, function()
			local err = AdminService.run(player, action, payload)
			NetService.get("Notify"):FireClient(player, `notify.admin.{err or "done"}`)
			AdminService.push(player, tab)
		end)
	end)
end

return AdminService
