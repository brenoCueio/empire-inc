--!strict
--[[
	PromptController: traduz todo aviso de interação (ProximityPrompt) no
	idioma deste jogador, quando aparece e quando o idioma muda. Quem cria o
	aviso grava só chaves (Logic/PromptText); aqui vira texto.
]]

local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PromptText = require(ReplicatedStorage.Shared.Logic.PromptText)
local ClientState = require(script.Parent.Parent.ClientState)

local PromptController = {}

local lastLocale: string? = nil

local function applyAll()
	local loc = ClientState.locale()
	for _, d in Workspace:GetDescendants() do
		if d:IsA("ProximityPrompt") then
			PromptText.apply(d, loc)
		end
	end
end

function PromptController.start()
	ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt)
		PromptText.apply(prompt, ClientState.locale())
	end)
	ClientState.subscribe(function()
		local loc = ClientState.locale()
		if loc ~= lastLocale then
			lastLocale = loc
			applyAll()
		end
	end)
end

return PromptController
