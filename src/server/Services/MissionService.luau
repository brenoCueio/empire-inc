--!strict
--[[
	MissionService: objetivos opcionais de Bônus e Conquistas.

	A cada 2 s confere os objetivos de cada jogador (MissionLogic) e paga os
	novos na carteira pessoal pelo EconomyService, com id estável: um objetivo
	nunca paga duas vezes, nem em outro servidor. O jogador pode escolher um
	para acompanhar na tela (TrackGoal).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Missions = require(ReplicatedStorage.Shared.Config.Missions)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local MissionLogic = require(ReplicatedStorage.Shared.Logic.MissionLogic)
local Validate = require(ReplicatedStorage.Shared.Logic.Validate)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local NetService = require(script.Parent.NetService)
local RewardService = require(script.Parent.RewardService)
local SecurityService = require(script.Parent.SecurityService)
local StateService = require(script.Parent.StateService)

local MissionService = {}

local INTERVAL = 2

-- Muitos de uma vez (perfil antigo que já tinha alcançado vários): um aviso só.
local MANY = 3

function MissionService.check(player: Player)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	local new = MissionLogic.advance(profile, Missions, Products.BUSINESS_ID)
	if #new == 0 then
		return
	end
	local total = 0
	for _, m in new do
		total += m.reward
		EconomyService.transact(player, {
			id = `mission_{player.UserId}_{m.id}`,
			to = "personal",
			amount = m.reward,
			reason = "mission.reward",
			category = "income",
		})
		if #new < MANY then
			NetService.get("Notify"):FireClient(player, "notify.mission.done", {
				name = `@mission.{m.id}`,
				amount = m.reward,
			})
		end
	end
	if #new >= MANY then
		NetService.get("Notify")
			:FireClient(player, "notify.mission.many", { n = #new, amount = total })
	end
	StateService.markDirty(player)
	RewardService.push(player)
end

function MissionService.init()
	StateService.addProvider(function(player: Player, state: any)
		local profile = DataService.getProfile(player)
		if not profile then
			return
		end
		-- Só o que o jogador escolheu acompanhar; por padrão, nenhum.
		local m, progress = MissionLogic.tracked(profile, Missions, Products.BUSINESS_ID)
		state.mission = if m
			then { id = m.id, icon = m.icon, progress = progress, target = m.target }
			else nil
	end)
	RewardService.addView(function(_, profile: any, out: any)
		out.goals = MissionLogic.view(profile, Missions, Products.BUSINESS_ID)
		out.track = profile.missions.track
	end)
end

function MissionService.start()
	SecurityService.listen("TrackGoal", {
		capacity = 4,
		perSecond = 2,
		validate = function(id: any, ...)
			return select("#", ...) == 0 and (id == "" or Validate.identifier(id, 32))
		end,
	}, function(player: Player, id: string)
		local profile = DataService.getProfile(player)
		if profile and MissionLogic.track(profile, Missions, id) then
			StateService.markDirty(player)
			RewardService.push(player)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(INTERVAL)
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(MissionService.check, player)
				if not ok then
					warn(`[MissionService] {player.UserId}: {err}`)
				end
			end
		end
	end)
end

return MissionService
