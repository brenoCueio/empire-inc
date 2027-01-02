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
		-- Aviso da tela (Interactable desligado) não é alvo de clique.
		local passive = above.Interactable == false
		if
			not passive
			and (above.BackgroundTransparency < 1 or (screen and above:IsDescendantOf(screen)))
		then
			return nil
		end
	end
	return target
end

-- Clique ao lado do botão, no fundo do próprio painel (o "Fechar" do Mapa, no
-- teste na tela): vale até SLOP pontos de distância. Só quando embaixo do
-- mouse está um fundo que contém o botão; outro botão nunca perde o clique.
ClickReach.SLOP = 16
function ClickReach.near(x: number, y: number, under: { any }, buttons: { [any]: any }): any?
	local back = under[1]
	if not back or back:IsA("GuiButton") or back:IsA("TextBox") then
		return nil
	end
	local best, distance = nil, ClickReach.SLOP
	for button in buttons do
		if button:IsDescendantOf(back) then
			local shown = true
			local at = button
			while shown and at ~= back do
				shown = not at:IsA("GuiObject") or at.Visible
				-- Linha rolada para fora da lista não está na tela.
				if shown and at.ClipsDescendants then
					local p, s = at.AbsolutePosition, at.AbsoluteSize
					shown = x >= p.X and y >= p.Y and x <= p.X + s.X and y <= p.Y + s.Y
				end
				at = at.Parent
			end
			local p, s = button.AbsolutePosition, button.AbsoluteSize
			local dx = math.max(p.X - x, 0, x - p.X - s.X)
			local dy = math.max(p.Y - y, 0, y - p.Y - s.Y)
			local d = math.max(dx, dy)
			if shown and d <= distance then
				best, distance = button, d
			end
		end
	end
	return best
end

return ClickReach
