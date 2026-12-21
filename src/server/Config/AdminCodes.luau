--!strict
--[[
	Códigos administrativos de teste. Fica no ServerScriptService: NUNCA é
	replicado ao cliente, então o texto do código não aparece em scripts do
	cliente. Só funciona em DEV e TESTE (o DevToolsService nem escuta o remote
	em produção) e só para os UserIds listados em cada código.
]]

export type Code = { amount: number, users: { [number]: boolean }, repeatable: boolean }

return table.freeze({
	BRENODINHEIROTESTE = {
		amount = 100_000,
		users = { [3183035033] = true }, -- Breno
		repeatable = true,
	},
} :: { [string]: Code })
