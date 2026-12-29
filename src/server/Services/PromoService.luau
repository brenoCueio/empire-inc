--!strict
--[[
	PromoService: códigos digitados no painel do presente (V50, P3).

	Códigos oficiais vêm do LiveOpsService, com validade, total de resgates e
	limite por jogador. O código de teste (AdminCodes) só existe em DEV e
	TESTE e só para os UserIds dele. O texto certo nunca vai ao cliente.

	Ordem do resgate: reserva a vaga no contador geral e só então marca o uso
	no perfil e entrega, no mesmo passo. Uma falha no meio perde a vaga,
	nunca paga duas vezes.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdminCodes = require(script.Parent.Parent.Config.AdminCodes)
local Environment = require(ReplicatedStorage.Shared.Config.Environment)
local Rewards = require(ReplicatedStorage.Shared.Config.Rewards)
local CalendarLogic = require(ReplicatedStorage.Shared.Logic.CalendarLogic)
local LiveLogic = require(ReplicatedStorage.Shared.Logic.LiveLogic)
local RewardLogic = require(ReplicatedStorage.Shared.Logic.RewardLogic)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local LiveOpsService = require(script.Parent.LiveOpsService)
local NetService = require(script.Parent.NetService)
local RewardService = require(script.Parent.RewardService)
local SecurityService = require(script.Parent.SecurityService)
local StateService = require(script.Parent.StateService)

local PromoService = {}

local GEMS_SHOWN = 12

local busy: { [Player]: boolean } = {}

local function notify(player: Player, key: string, params: { [string]: any }?)
	NetService.get("Notify"):FireClient(player, key, params)
end

local function redeemTest(player: Player, key: string): boolean
	local code = AdminCodes[key]
	if
		not code
		or not code.users[player.UserId]
		or not Environment.devToolsAllowed(DataService.environment)
	then
		return false
	end
	if
		EconomyService.transact(player, {
			to = "personal",
			amount = code.amount,
			reason = "code.admin",
			category = "admin",
		})
	then
		notify(player, "notify.code.ok", { amount = code.amount })
	end
	return true
end

-- Devolve o motivo da recusa (nil = entregue).
function PromoService.redeem(player: Player, text: string): string?
	local key = LiveLogic.codeKey(text)
	local profile = DataService.getProfile(player)
	if not key or not profile then
		return "invalid"
	end
	local code = LiveOpsService.doc().codes[key]
	local state = RewardService.state(profile)
	local date = CalendarLogic.key(CalendarLogic.toDate(RewardService.today(player)))
	local err = LiveLogic.codeError(code, LiveLogic.usedCount(state, key), date)
	if err then
		return err
	end
	-- Modo de teste: não gasta a vaga de ninguém (o perfil não é salvo).
	if code.max > 0 and not DataService.inSandbox(player) then
		local got = LiveOpsService.count(`code_{key}`, 1, code.max)
		if got ~= "ok" then
			return if got == "full" then "soldOut" else "tryLater"
		end
		if DataService.getProfile(player) ~= profile then
			LiveOpsService.count(`code_{key}`, -1) -- saiu ou trocou de perfil: devolve
			return "tryLater"
		end
	end
	LiveLogic.forget(state, LiveOpsService.doc())
	LiveLogic.use(state, key, os.time())
	local n = LiveLogic.usedCount(state, key)
	RewardService.grant(player, "code", code.r, `code_{player.UserId}_{key}_{code.t}_{n}`, key)
	return nil
end

local function dateOf(player: Player): string
	return CalendarLogic.key(CalendarLogic.toDate(RewardService.today(player)))
end

-- Campanhas abertas que este jogador ainda não resgatou.
local function waiting(player: Player, profile: any): { any }
	local out = {}
	local date, state = dateOf(player), RewardService.state(profile)
	for id, c in LiveOpsService.doc().campaigns do
		if LiveLogic.campaignOpen(c, date) and LiveLogic.usedCount(state, "@" .. id) == 0 then
			table.insert(out, { id = id, m = c.m, r = c.r, to = c.to, t = c.t })
		end
	end
	table.sort(out, function(a, b)
		return if a.t ~= b.t then a.t < b.t else a.id < b.id
	end)
	return out
end

function PromoService.claimCampaign(player: Player, id: string): string?
	local profile = DataService.getProfile(player)
	local campaign = LiveOpsService.doc().campaigns[id]
	if not profile or not LiveLogic.campaignOpen(campaign, dateOf(player)) then
		return "expired"
	end
	local state = RewardService.state(profile)
	if LiveLogic.usedCount(state, "@" .. id) > 0 then
		return "used"
	end
	LiveLogic.use(state, "@" .. id, os.time())
	RewardService.grant(
		player,
		"campaign",
		campaign.r,
		`campaign_{player.UserId}_{id}`,
		`{campaign.m} ({campaign.by})`
	)
	return nil
end

function PromoService.init()
	RewardService.addView(function(player: Player, profile: any, out: any)
		out.campaigns = {}
		for _, c in waiting(player, profile) do
			local grants = {}
			for _, r in c.r do
				table.insert(grants, RewardLogic.resolve(r, 0, 1, Rewards))
			end
			table.insert(out.campaigns, { id = c.id, m = c.m, g = grants })
		end
		-- Histórico de diamantes, do mais novo ao mais antigo.
		out.gems = {}
		local hist = profile.gems and profile.gems.hist or {}
		for i = #hist, math.max(1, #hist - GEMS_SHOWN + 1), -1 do
			table.insert(out.gems, { s = hist[i].s, n = hist[i].n, t = hist[i].t })
		end
	end)
	StateService.addProvider(function(player: Player, state: any)
		local profile = DataService.getProfile(player)
		state.campaigns = if profile then #waiting(player, profile) else 0
	end)
	LiveOpsService.onChanged(function()
		for _, player in Players:GetPlayers() do
			if DataService.getProfile(player) then
				StateService.markDirty(player)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
	end)
end

function PromoService.start()
	SecurityService.listen("ClaimCampaign", {
		capacity = 3,
		perSecond = 1,
		validate = function(id: any, ...)
			return select("#", ...) == 0 and type(id) == "string" and #id <= 40
		end,
	}, function(player: Player, id: string)
		local err = PromoService.claimCampaign(player, id)
		if err then
			notify(player, `notify.campaignGift.{err}`)
		end
	end)
	SecurityService.listen("RedeemCode", {
		capacity = 3,
		perSecond = 0.5,
		validate = function(text: any, ...)
			return select("#", ...) == 0 and type(text) == "string" and #text <= 40
		end,
	}, function(player: Player, text: string)
		if busy[player] then
			return
		end
		if redeemTest(player, string.upper((string.gsub(text, "%s", "")))) then
			return
		end
		busy[player] = true
		local ok, err = pcall(PromoService.redeem, player, text)
		busy[player] = nil
		if not ok then
			warn(`[Promo] {player.UserId}: {err}`)
			notify(player, "notify.code.tryLater")
		elseif err then
			notify(player, `notify.code.{err}`)
		end
	end)
end

return PromoService
