--!strict
--[[
	Build: regras de venda e de personalização de itens (valores ajustáveis).
	Limites de tamanho e de quantidade ficam em Config/Estate.
	Módulo PURO.
]]

return table.freeze({
	-- Retirar uma peça devolve esta fração do que foi pago (Breno, 2026-12-29:
	-- "se eu tirei do mapa, volta o dinheiro pro bolso"). Nunca passe de 1.
	SELL_REFUND = 1,
	-- Retirar logo depois de trocar uma parede traz a parede antiga de volta.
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
		-- 17+ (acabamentos; só acrescente no fim: o índice fica salvo)
		{ 250, 246, 232 }, -- creme
		{ 232, 220, 196 }, -- bege
		{ 196, 112, 80 }, -- terracota
		{ 160, 66, 50 }, -- tijolo
		{ 128, 132, 92 }, -- oliva
		{ 46, 96, 64 }, -- verde-floresta
		{ 170, 222, 196 }, -- menta
		{ 160, 204, 236 }, -- céu
		{ 34, 84, 100 }, -- petróleo
		{ 214, 170, 60 }, -- mostarda
		{ 196, 160, 116 }, -- carvalho
		{ 86, 58, 40 }, -- nogueira
		{ 122, 124, 124 }, -- concreto
		{ 196, 200, 204 }, -- aço escovado
		{ 226, 228, 230 }, -- inox
		{ 120, 104, 88 }, -- bronze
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
		-- 13+ (só acrescente no fim)
		"Slate",
		"Cobblestone",
		"Pavement",
		"Plaster",
		"CeramicTiles",
		"Carpet",
		"Leather",
		"Sandstone",
		"Limestone",
		"Basalt",
		"Foil",
		"CorrodedMetal",
		"Rubber",
		"ClayRoofTiles",
		"Neon",
	}),
	-- Acabamentos prontos: cor (PALETTE) + material (MATERIALS) com nome.
	FINISHES = table.freeze({
		{ id = "concreteExposed", c = 29, m = 6 },
		{ id = "concretePolished", c = 3, m = 13 },
		{ id = "brickExposed", c = 20, m = 5 },
		{ id = "plasterWhite", c = 1, m = 16 },
		{ id = "oak", c = 27, m = 3 },
		{ id = "walnut", c = 28, m = 3 },
		{ id = "deck", c = 14, m = 4 },
		{ id = "brushedSteel", c = 30, m = 9 },
		{ id = "inox", c = 31, m = 23 },
		{ id = "aluminum", c = 2, m = 9 },
		{ id = "blackSteel", c = 4, m = 10 },
		{ id = "glassClear", c = 1, m = 12 },
		{ id = "glassSmoked", c = 4, m = 12 },
		{ id = "glassBronze", c = 32, m = 12 },
		{ id = "marbleWhite", c = 1, m = 7 },
		{ id = "graniteBlack", c = 16, m = 8 },
		{ id = "ceramic", c = 17, m = 17 },
		{ id = "porcelain", c = 2, m = 17 },
		{ id = "terracotta", c = 19, m = 17 },
		{ id = "carpetNavy", c = 5, m = 18 },
		{ id = "leatherBrown", c = 15, m = 19 },
		{ id = "stone", c = 18, m = 20 },
		{ id = "neonGold", c = 9, m = 27 },
	}),
})
