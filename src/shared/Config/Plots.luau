--!strict
--[[
	Plots: regras de terrenos (escrituras). Ver GDD, "Cidade e sistema de terrenos".
	Replicado para o cliente só para exibição; o servidor decide tudo.
]]

return table.freeze({
	-- Quantas escrituras um jogador pode ter nesta versão.
	MAX_DEEDS = 1,
	-- O primeiro terreno é gratuito; os seguintes custam o preço do tamanho.
	FIRST_LOT_FREE = true,
	PRICE = table.freeze({ P = 15000, M = 60000, G = 250000 }),
	-- Distância máxima (studs) entre o jogador e o centro do terreno para comprar.
	CLAIM_DISTANCE = 60,
})
