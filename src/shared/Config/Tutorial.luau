--!strict
--[[
	Tutorial: passos do tutorial introdutório, em ordem.
	Cada versão do jogo acrescenta passos antes de "done". O texto de cada passo
	fica em Strings: "tutorial.<passo>.title" e "tutorial.<passo>.body".
]]

return table.freeze({
	-- Os primeiros 30 minutos (cap. 4): terreno, fachada, balcão e expositor,
	-- mercadoria, abastecer, abrir, primeira venda e primeira contratação.
	-- Só acrescentar ou reordenar antes de "done"; um passo removido faz o
	-- perfil voltar a "welcome" (TutorialService).
	STEPS = table.freeze({
		"welcome",
		"build",
		"brand",
		"counter",
		"display",
		"order",
		"stock",
		"open",
		"sale",
		"hire",
		"done",
	}),
	-- Passos que o jogador conclui só tocando em "OK" (os outros o servidor
	-- avança quando a ação acontece).
	ACK_STEPS = table.freeze({ welcome = true }),
})
