--!strict
--[[
	ClickReach: qual botão o jogador quis apertar, pelo lugar do clique.

	Alguns cliques chegam ao jogo mas não ao botão (o X de Finanças, no teste
	na tela). Recebe as peças que estão embaixo do mouse, de cima para baixo, e
	acha o botão registrado. Peça visível por cima dele, ou qualquer camada da
	mesma tela, continua valendo: nesses casos o clique não era para o botão.
	Módulo PURO (só lê BackgroundTransparency, IsDescendantOf e a tela).
]]

local ClickReach = {}

function ClickReach.find(under: { any }, buttons: { [any]: any }): any?
	local target, depth = nil, 0
	for n, object in under do
		for button in buttons do
			if object == button or object:IsDescendantOf(button) then
				target, depth = button, n
				break
			end
		end
		if target then
			break
		end
	end
	if not target then
		return nil
	end
	local screen = target:FindFirstAncestorWhichIsA("LayerCollector")
	for n = 1, depth - 1 do
		local above = under[n]
		if above.BackgroundTransparency < 1 or (screen and above:IsDescendantOf(screen)) then
			return nil
		end
	end
	return target
end

return ClickReach
