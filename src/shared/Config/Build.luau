--!strict
--[[
	Build: regras de venda e de personalização de itens (valores ajustáveis).
	Limites de tamanho e de quantidade ficam em Config/Estate.
	Módulo PURO.
]]

return table.freeze({
	-- Vender um item devolve esta fração do preço...
	SELL_REFUND = 0.5,
	-- ...mas desfazer logo depois de colocar devolve tudo.
	UNDO_WINDOW = 60, -- segundos
	-- Cores que o jogador pode escolher (índice salvo no layout).
	PALETTE = table.freeze({
		{ 246, 244, 238 }, -- branco gelo
		{ 214, 210, 200 }, -- areia
		{ 150, 156, 168 }, -- cinza
		{ 52, 56, 66 }, -- grafite
		{ 24, 32, 56 }, -- azul-marinho Empire
		{ 74, 120, 200 }, -- azul
		{ 92, 186, 200 }, -- turquesa
		{ 86, 160, 90 }, -- verde
		{ 255, 196, 61 }, -- dourado Empire
		{ 240, 140, 60 }, -- laranja
		{ 214, 70, 70 }, -- vermelho
		{ 200, 110, 170 }, -- rosa
		{ 130, 96, 190 }, -- roxo
		{ 168, 118, 72 }, -- madeira clara
		{ 110, 76, 50 }, -- madeira escura
		{ 20, 20, 24 }, -- preto
	}),
	-- Materiais que o jogador pode escolher (nomes de Enum.Material).
	MATERIALS = table.freeze({
		"SmoothPlastic",
		"Plastic",
		"Wood",
		"WoodPlanks",
		"Brick",
		"Concrete",
		"Marble",
		"Granite",
		"Metal",
		"DiamondPlate",
		"Fabric",
		"Glass",
	}),
})
