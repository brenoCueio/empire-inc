--!strict
--[[
	Modal: um painel grande por vez (prompt mestre: nada de dois modais
	concorrentes). Cada painel se registra uma vez; quando um fica visível,
	os outros fecham. onHide roda sempre que o painel some (pelo botão,
	atalho ou porque outro abriu), para devolver o HUD e o foco.
]]

local Modal = {}

local TweenService = game:GetService("TweenService")

local SoundController = require(script.Parent.Controllers.SoundController)

-- Sempre uma função (nunca nil): painel sem onHide guardado como nil
-- sumiria da tabela e ninguém o fecharia (falha do reteste 0g).
local NOOP = function() end
local OPEN = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local panels: { [GuiObject]: () -> () } = {}
local allClosed: (() -> ())? = nil

-- Chamado quando o último painel fecha (o HUD volta a aparecer).
function Modal.setAllClosed(callback: () -> ())
	allClosed = callback
end

function Modal.anyOpen(): boolean
	for panel in panels do
		if panel.Visible then
			return true
		end
	end
	return false
end

function Modal.register(panel: GuiObject, onHide: (() -> ())?)
	panels[panel] = onHide or NOOP
	-- Painéis feitos com UI/Panel já trazem a própria animação de abrir; os
	-- outros ganham a mesma aqui, para todas as telas abrirem do mesmo jeito.
	local pop: UIScale? = nil
	if not panel:FindFirstChildOfClass("UIScale") then
		local scale = Instance.new("UIScale")
		scale.Name = "Pop"
		scale.Parent = panel
		pop = scale
	end
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if panel.Visible then
			SoundController.play("open")
			if pop then
				pop.Scale = 0.92
				TweenService:Create(pop, OPEN, { Scale = 1 }):Play()
			end
			for other in panels do
				if other ~= panel and other.Visible then
					other.Visible = false
				end
			end
		else
			panels[panel]()
			if allClosed and not Modal.anyOpen() then
				allClosed()
			end
		end
	end)
end

return Modal
