--!strict
--[[
	TutorialService: guarda e avança o passo do tutorial de cada jogador.
	O servidor decide quando um passo termina; o cliente só mostra.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)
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
	StateService.markDirty(player)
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

	-- Perfis antigos com passo desconhecido voltam para um passo válido.
	DataService.onProfileLoaded(function(player, profile)
		if not indexOf(profile.tutorial.step) then
			profile.tutorial.step = if next(profile.deeds) then "done" else "claimLot"
			StateService.markDirty(player)
		end
	end)
end

return TutorialService
