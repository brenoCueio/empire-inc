--!strict
--[[
	Modal: um painel grande por vez (prompt mestre: nada de dois modais
	concorrentes). Cada painel se registra uma vez; quando um fica visível,
	os outros fecham. onHide roda sempre que o painel some (pelo botão,
	atalho ou porque outro abriu), para devolver o HUD e o foco.
]]

local Modal = {}

local panels: { [GuiObject]: (() -> ())? } = {}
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
	panels[panel] = onHide
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if panel.Visible then
			for other in panels do
				if other ~= panel and other.Visible then
					other.Visible = false
				end
			end
		else
			local hide = panels[panel]
			if hide then
				hide()
			end
			if allClosed and not Modal.anyOpen() then
				allClosed()
			end
		end
	end)
end

return Modal
