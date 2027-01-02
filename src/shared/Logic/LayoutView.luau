--!strict
--[[
	LayoutView: só as peças que funcionam, sem passar pelo terreno inteiro.

	Num terreno cheio, a maior parte das peças é piso, parede e forro: a loja
	nunca pergunta nada a elas, mas cada conta da simulação passava por todas,
	várias vezes por segundo. Aqui fica guardada a lista das que importam.

	A visão tem as MESMAS fichas do layout (não são cópias), então mudar a
	posição de uma peça já vale na lista. Quem põe, tira ou move peças chama
	`touch`. Por segurança, a lista também se refaz sozinha
	depois de MAX_AGE segundos.

	Módulo PURO: o relógio e a regra de quais peças importam vêm de fora.
]]

local LayoutView = {}

LayoutView.MAX_AGE = 1

type View = { at: number, list: { [string]: any } }
-- Chave fraca: terreno descarregado some da memória junto com o perfil.
local views: { [any]: View } = setmetatable({}, { __mode = "k" }) :: any

-- Quantas vezes o layout mudou: quem confere o terreno de tempos em tempos
-- (acesso, vagas) pula a conferência quando o número é o mesmo.
local changes: { [any]: number } = setmetatable({}, { __mode = "k" }) :: any

-- O layout ganhou, perdeu ou mudou de lugar uma peça.
function LayoutView.touch(layout: { [string]: any })
	views[layout] = nil
	changes[layout] = (changes[layout] or 0) + 1
end

function LayoutView.revision(layout: { [string]: any }): number
	return changes[layout] or 0
end

-- Não mude a tabela devolvida: ela é reaproveitada.
function LayoutView.of(
	layout: { [string]: any },
	keep: (itemId: string) -> boolean,
	now: number
): { [string]: any }
	local view = views[layout]
	if view and now >= view.at and now - view.at < LayoutView.MAX_AGE then
		return view.list
	end
	local list = {}
	for pid, e in layout do
		if type(e) == "table" and keep(e.i) then
			list[pid] = e
		end
	end
	views[layout] = { at = now, list = list }
	return list
end

return LayoutView
