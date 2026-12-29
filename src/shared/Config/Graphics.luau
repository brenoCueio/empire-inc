--!strict
--[[
	Graphics: níveis de qualidade gráfica e volumes (diretriz do Breno, 29/12).
	Só muda o que ESTE aparelho desenha e toca. Nada aqui entra em cliente,
	venda, preço ou receita: o servidor apenas guarda a escolha.
	Cada opção tem uma lista de degraus; os níveis prontos escolhem um degrau
	por opção, e o jogador pode trocar cada uma. Módulo PURO.
]]

local Graphics = {}

export type Option = {
	id: string,
	values: { number }, -- o que cada degrau vale (0 = desligado)
	labels: { string }, -- chave de texto gfx.step.*
}

local FIVE = { "min", "low", "medium", "high", "max" }

Graphics.OPTIONS = {
	-- Multiplica a distância de portas, trânsito e decorações animadas.
	{ id = "distance", values = { 0.35, 0.55, 0.75, 1, 1.4 }, labels = FIVE },
	-- Mercadoria unidade por unidade nas prateleiras.
	{ id = "products", values = { 0.35, 0.55, 0.75, 1, 1.4 }, labels = FIVE },
	-- Quantos clientes aparecem com o boneco completo e o simples.
	{ id = "npcs", values = { 0.3, 0.5, 0.75, 1, 1.4 }, labels = FIVE },
	-- Efeitos rápidos (venda, entrega, comemoração).
	{ id = "effects", values = { 0, 1 }, labels = { "off", "on" } },
	-- Quantidade de partículas em cada efeito.
	{
		id = "particles",
		values = { 0, 0.4, 0.7, 1, 1.5 },
		labels = { "off", "low", "medium", "high", "max" },
	},
	{ id = "shadows", values = { 0, 1 }, labels = { "off", "on" } },
	-- Quadros por segundo das decorações que se mexem.
	{ id = "decor", values = { 0, 15, 30, 60 }, labels = { "off", "low", "medium", "high" } },
	-- Alcance das luzes decorativas dos itens.
	{ id = "lights", values = { 0, 0.6, 1 }, labels = { "off", "low", "high" } },
} :: { Option }

-- Degrau de cada opção em cada nível.
Graphics.PRESETS = {
	economy = {
		distance = 1,
		products = 1,
		npcs = 1,
		effects = 1,
		particles = 1,
		shadows = 1,
		decor = 1,
		lights = 1,
	},
	low = {
		distance = 2,
		products = 2,
		npcs = 2,
		effects = 2,
		particles = 2,
		shadows = 1,
		decor = 2,
		lights = 2,
	},
	medium = {
		distance = 3,
		products = 3,
		npcs = 3,
		effects = 2,
		particles = 3,
		shadows = 2,
		decor = 3,
		lights = 3,
	},
	-- Igual ao jogo antes deste menu.
	high = {
		distance = 4,
		products = 4,
		npcs = 4,
		effects = 2,
		particles = 4,
		shadows = 2,
		decor = 3,
		lights = 3,
	},
	ultra = {
		distance = 5,
		products = 5,
		npcs = 5,
		effects = 2,
		particles = 5,
		shadows = 2,
		decor = 4,
		lights = 3,
	},
} :: { [string]: { [string]: number } }

Graphics.LEVELS = { "economy", "low", "medium", "high", "ultra" }

-- Automático: mede quadros por segundo e troca um nível por vez.
Graphics.AUTO = {
	START_PC = 4,
	START_TOUCH = 2,
	MAX_PC = 5,
	MAX_TOUCH = 3,
	SAMPLE = 10, -- segundos por medida
	DOWN_PC = 45, -- abaixo disso em 2 medidas seguidas, desce
	DOWN_TOUCH = 27,
	UP = 57, -- acima disso em 4 medidas seguidas, sobe
	DOWN_AFTER = 2,
	UP_AFTER = 4,
	HOLD = 300, -- depois de descer, espera isto antes de tentar subir
}

-- Volumes de 0 a 10 por canal; "master" multiplica todos.
Graphics.VOLUMES = { "master", "sfx", "ui", "vehicle", "ambient" }
Graphics.VOLUME_MAX = 10
Graphics.VOLUME_DEFAULT = { master = 10, sfx = 10, ui = 10, vehicle = 10, ambient = 8 }

return Graphics
