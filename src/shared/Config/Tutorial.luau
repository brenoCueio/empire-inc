--!strict
--[[
	Tutorial: passos do tutorial introdutório, em ordem.
	Cada versão do jogo acrescenta passos antes de "done". O texto de cada passo
	fica em Strings: "tutorial.<passo>.title" e "tutorial.<passo>.body".
]]

return table.freeze({
	STEPS = table.freeze({ "claimLot", "welcome", "done" }),
	-- Passos que o jogador conclui só tocando em "OK" (os outros o servidor
	-- avança quando a ação acontece).
	ACK_STEPS = table.freeze({ welcome = true }),
})
