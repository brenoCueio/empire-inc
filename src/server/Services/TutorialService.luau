--!strict
--[[
	TutorialService: guarda e avança o passo do tutorial de cada jogador.
	O servidor decide quando um passo termina; o cliente só mostra.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Players = game:GetService("Players")

local Store = require(ReplicatedStorage.Shared.Config.Store)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)
local TutorialLogic = require(ReplicatedStorage.Shared.Logic.TutorialLogic)
local Validate = require(ReplicatedStorage.Shared.Logic.Validate)
local DataService = require(script.Parent.DataService)
local SecurityService = require(script.Parent.SecurityService)
local StateService = require(script.Parent.StateService)

local TutorialService = {}

local function indexOf(step: string): number?
	return table.find(Tutorial.STEPS, step)
end

-- Avança para o passo seguinte, mas só se o jogador estiver em `fromStep`.
function TutorialService.complete(player: Player, fromStep: string)
	local profile = DataService.getProfile(player)
	if not profile or profile.tutorial.step ~= fromStep then
		return
	end
	local index = indexOf(fromStep)
	if not index then
		return
	end
	profile.tutorial.step = Tutorial.STEPS[index + 1] or "done"
	TutorialLogic.advance(profile, Tutorial.STEPS, Store)
	StateService.markDirty(player)
end

-- Confere se o jogador já cumpriu o passo atual (ou vários) por conta própria.
function TutorialService.check(player: Player)
	local profile = DataService.getProfile(player)
	if profile and TutorialLogic.advance(profile, Tutorial.STEPS, Store) then
		StateService.markDirty(player)
	end
end

function TutorialService.init() end

function TutorialService.start()
	SecurityService.listen("TutorialAck", {
		capacity = 3,
		perSecond = 1,
		validate = function(step: any, ...)
			return select("#", ...) == 0
				and Validate.identifier(step, 32)
				and Tutorial.ACK_STEPS[step] == true
		end,
	}, function(player: Player, step: string)
		TutorialService.complete(player, step)
	end)

	local function noArgs(...)
		return select("#", ...) == 0
	end
	SecurityService.listen(
		"TutorialSkip",
		{ capacity = 2, perSecond = 0.5, validate = noArgs },
		function(player)
			local profile = DataService.getProfile(player)
			if profile and TutorialLogic.skip(profile) then
				StateService.markDirty(player)
			end
		end
	)
	SecurityService.listen(
		"TutorialResume",
		{ capacity = 2, perSecond = 0.5, validate = noArgs },
		function(player)
			local profile = DataService.getProfile(player)
			if
				profile
				and profile.tutorial.step == "done"
				and TutorialLogic.resume(profile, Tutorial.STEPS, Store)
			then
				StateService.markDirty(player)
			end
		end
	)

	task.spawn(function()
		while true do
			task.wait(2)
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(TutorialService.check, player)
				if not ok then
					warn(`[TutorialService] {player.UserId}: {err}`)
				end
			end
		end
	end)

	-- Perfis antigos com passo desconhecido voltam para um passo válido.
	DataService.onProfileLoaded(function(player, profile)
		if not indexOf(profile.tutorial.step) then
			profile.tutorial.step = "welcome"
			StateService.markDirty(player)
		end
	end)
end

return TutorialService
