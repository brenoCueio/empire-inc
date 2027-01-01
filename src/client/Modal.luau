--!strict
--[[
	Modal: um painel grande por vez (prompt mestre: nada de dois modais
	concorrentes). Cada painel se registra uma vez; quando um fica visível,
	os outros fecham. onHide roda sempre que o painel some (pelo botão,
	atalho ou porque outro abriu), para devolver o HUD e o foco.
]]

local Modal = {}

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local ClientState = require(script.Parent.ClientState)
local SoundController = require(script.Parent.Controllers.SoundController)
local Theme = require(script.Parent.UI.Theme)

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

-- Com a câmera em primeira pessoa, o Roblox prende o mouse no centro da tela e
-- nenhum botão recebe o clique (reteste 0fx: o X das Finanças, abertas pela
-- tecla J). Enquanto houver painel aberto, o mouse fica solto; ao fechar, a
-- câmera volta a cuidar dele sozinha. Girar com o botão direito não muda.
local FREE = "EmpireFreeMouse"
local free = false
local clicks: RBXScriptConnection? = nil
local small: { GuiObject } = {} -- janelas pequenas que também precisam do mouse
local function freeMouse()
	local on = Modal.anyOpen()
	for _, window in small do
		on = on or window.Visible
	end
	if on == free then
		return
	end
	free = on
	if on then
		RunService:BindToRenderStep(FREE, Enum.RenderPriority.Last.Value, function()
			if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
				UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			end
		end)
		-- Só DEV e TESTE: um clique perdido diz no log onde caiu e em quê.
		clicks = UserInputService.InputBegan:Connect(function(input, processed)
			local state = ClientState.get()
			if
				input.UserInputType ~= Enum.UserInputType.MouseButton1
				or not (state and state.devTools)
			then
				return
			end
			local under = Players.LocalPlayer.PlayerGui:GetGuiObjectsAtPosition(
				input.Position.X,
				input.Position.Y
			)
			print(
				"[Painel] clique",
				math.floor(input.Position.X),
				math.floor(input.Position.Y),
				"processed=",
				processed,
				UserInputService.MouseBehavior,
				under[1] and under[1]:GetFullName() or "nada",
				"fechar=",
				Theme.pressRects(under[1] and under[1]:FindFirstAncestorWhichIsA("LayerCollector"))
			)
		end)
	else
		RunService:UnbindFromRenderStep(FREE)
		if clicks then
			clicks:Disconnect()
			clicks = nil
		end
	end
end

-- Janela pequena (elevador): não fecha os painéis, mas precisa do mouse solto.
function Modal.needsMouse(window: GuiObject)
	table.insert(small, window)
	window:GetPropertyChangedSignal("Visible"):Connect(freeMouse)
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
		freeMouse()
	end)
end

return Modal
