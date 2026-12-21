--!strict
--[[
	MissionService: missões de introdução da loja (V0.3e).

	A cada 2 s confere a missão atual de cada jogador (MissionLogic) e paga a
	recompensa na carteira pessoal pelo EconomyService, com id estável por
	missão: uma missão nunca paga duas vezes, nem em outro servidor.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Missions = require(ReplicatedStorage.Shared.Config.Missions)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local MissionLogic = require(ReplicatedStorage.Shared.Logic.MissionLogic)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local NetService = require(script.Parent.NetService)
local StateService = require(script.Parent.StateService)

local MissionService = {}

local INTERVAL = 2

function MissionService.check(player: Player)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	for _, m in MissionLogic.advance(profile, Missions, Products.BUSINESS_ID) do
		EconomyService.transact(player, {
			id = `mission_{player.UserId}_{m.id}`,
			to = "personal",
			amount = m.reward,
			reason = "mission.reward",
			category = "income",
		})
		NetService.get("Notify"):FireClient(player, "notify.mission.done", {
			name = `@mission.{m.id}`,
			amount = m.reward,
		})
		StateService.markDirty(player)
	end
end

function MissionService.init()
	StateService.addProvider(function(player: Player, state: any)
		local profile = DataService.getProfile(player)
		if not profile then
			return
		end
		local m, progress = MissionLogic.current(profile, Missions, Products.BUSINESS_ID)
		state.mission = if m
			then {
				id = m.id,
				icon = m.icon,
				progress = progress,
				target = m.target,
				reward = m.reward,
				index = profile.missions.index,
				total = #Missions.LIST,
			}
			else nil
	end)
end

function MissionService.start()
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
