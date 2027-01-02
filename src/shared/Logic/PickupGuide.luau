--!strict
--[[
	PickupGuide: em que passo está a retirada no fornecedor (V50). Puro: olha
	só a situação do momento, então sair do jogo, trocar de ordem ou pular um
	passo nunca deixa a orientação presa.

	call -> board -> drive -> load -> return -> unload -> nil (acabou)
]]

local PickupGuide = {}

export type Now = {
	waiting: number, -- caixas pagas esperando no centro
	cargo: number, -- caixas no veículo
	capacity: number,
	spawned: boolean,
	seated: boolean,
	nearDC: boolean,
	nearDock: boolean,
}
export type Step = "call" | "board" | "drive" | "load" | "return" | "unload"

PickupGuide.STEPS = table.freeze({ "call", "board", "drive", "load", "return", "unload" })

function PickupGuide.step(now: Now): Step?
	if now.waiting <= 0 and now.cargo <= 0 then
		return nil
	end
	if not now.spawned then
		return "call"
	end
	local full = now.cargo >= now.capacity
	if now.waiting > 0 and not full and now.nearDC then
		return "load"
	end
	if now.cargo > 0 then
		if now.nearDock then
			return "unload"
		end
		return if now.seated then "return" else "board"
	end
	return if now.seated then "drive" else "board"
end

-- Para onde a rota aponta em cada passo.
function PickupGuide.target(step: Step): string
	if step == "board" then
		return "vehicle"
	elseif step == "drive" or step == "load" then
		return "supplier"
	elseif step == "return" or step == "unload" then
		return "dock"
	end
	return "none"
end

return PickupGuide
