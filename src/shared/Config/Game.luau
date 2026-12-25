--!strict
--[[
	Game: números gerais do jogo. Replicado para o cliente: nada secreto aqui,
	e o servidor nunca confia em um valor desses enviado pelo cliente.
	Os números de economia de cada etapa entram em arquivos próprios
	(Economy.luau, Plots.luau...) conforme o GDD.
]]

return table.freeze({
	GAME_NAME = "Empire Tycoon Inc.",
	-- Jogadores por servidor. Ajuste aqui E em Game Settings > Places > Server
	-- Size (Studio) ou no Creator Hub; um teste confere que a cidade tem
	-- terrenos para todos com folga para expandir.
	MAX_PLAYERS = 10,
	-- Ciclo de dia e noite
	DAY_LENGTH_MINUTES = 24, -- um dia inteiro no jogo
	DAY_START_CLOCK = 9, -- hora em que o servidor começa
	AUTOSAVE_INTERVAL = 60, -- segundos
	LOAD_RETRIES = 6,
	LOAD_RETRY_DELAY = 5, -- segundos entre tentativas de carregar o perfil
	STATE_SYNC_INTERVAL = 0.5, -- agrupa atualizações para o cliente
	DEFAULT_LOCALE = "pt-br",
	SUPPORTED_LOCALES = { "pt-br", "en" },
})
