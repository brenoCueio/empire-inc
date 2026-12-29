--!strict
-- UserIds que podem usar as ferramentas de teste na experiência de TESTE
-- privada (DevToolsService só aceita a lista com o ambiente "test"; no
-- Studio qualquer um usa, e em produção ninguém).
return table.freeze({
	[3183035033] = true, -- Breno (autorizado por ele em 2026-12-29, só TESTE)
} :: { [number]: boolean })
