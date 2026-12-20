--!strict
--[[
	ProfileSchema: formato do perfil salvo de cada jogador.

	Módulo PURO (não usa serviços do Roblox) para poder ser testado com Lune.

	Regras:
	- Todo campo novo entra com uma migração (MIGRATIONS[n] leva da versão n para n + 1).
	- Nunca apague ou renomeie campos sem migração: servidores antigos e novos
	  rodam ao mesmo tempo durante uma atualização.
	- Dinheiro é sempre inteiro (sem centavos).

	Separação financeira (requisito 5 do GDD):
	- personal: patrimônio pessoal do jogador (carteira).
	- businesses[id]: caixa de cada empresa, com faturamento e despesas próprios.
	O lucro de uma empresa é revenue - expenses; nunca é guardado, sempre calculado.
]]

local ProfileSchema = {}

ProfileSchema.CURRENT_VERSION = 2
ProfileSchema.MAX_BALANCE = 1_000_000_000_000 -- E$ 1 trilhão
ProfileSchema.STARTING_CASH = 5000
ProfileSchema.AUDIT_LOG_LIMIT = 50
ProfileSchema.RECENT_TX_LIMIT = 100

export type BusinessAccount = {
	cash: number,
	revenue: number, -- faturamento acumulado
	expenses: number, -- despesas acumuladas
	kind: string, -- tipo de empresa (ex.: "Minimarket")
	deedId: string?, -- escritura (lote) onde opera; nil para holdings/futuro
	-- Preparação para sociedades (requisito 4): dono e sócios com permissões.
	ownerUserId: number,
	partners: { [string]: { role: string, shareBasisPoints: number } },
}

export type AuditEntry = {
	id: string,
	from: string?,
	to: string?,
	amount: number,
	reason: string,
	at: number,
}

export type Profile = {
	schemaVersion: number,
	createdAt: number,
	personal: {
		cash: number,
		diamonds: number,
		lifetimeEarned: number,
		lifetimeSpent: number,
	},
	businesses: { [string]: BusinessAccount },
	deeds: { [string]: any },
	progression: { xp: number, level: number },
	settings: { locale: string? },
	ledger: {
		recentTxIds: { string },
		log: { AuditEntry },
	},
	-- Tutorial introdutório: id do passo atual (ver Shared.Config.Tutorial).
	tutorial: { step: string },
	receipts: {
		-- Compras já entregues no perfil mas ainda não confirmadas no livro
		-- permanente de compras (PurchaseLedger). Ver ReceiptProcessor.
		pending: { [string]: number },
	},
}

function ProfileSchema.default(now: number): Profile
	return {
		schemaVersion = ProfileSchema.CURRENT_VERSION,
		createdAt = now,
		personal = {
			cash = ProfileSchema.STARTING_CASH,
			diamonds = 0,
			lifetimeEarned = 0,
			lifetimeSpent = 0,
		},
		businesses = {},
		deeds = {},
		progression = { xp = 0, level = 1 },
		settings = {},
		ledger = { recentTxIds = {}, log = {} },
		tutorial = { step = "claimLot" },
		receipts = { pending = {} },
	}
end

-- MIGRATIONS[n] recebe um perfil na versão n e devolve na versão n + 1.
local MIGRATIONS: { [number]: (any) -> any } = {
	-- v1 -> v2 (V0.1): tutorial introdutório.
	[1] = function(p)
		local hasDeed = type(p.deeds) == "table" and next(p.deeds) ~= nil
		p.tutorial = { step = if hasDeed then "welcome" else "claimLot" }
		return p
	end,
}

-- Permite que os testes troquem as migrações; devolve as anteriores para restaurar.
function ProfileSchema._setMigrations(
	list: { [number]: (any) -> any },
	currentVersion: number
): ({ [number]: (any) -> any }, number)
	local previous, previousVersion = MIGRATIONS, ProfileSchema.CURRENT_VERSION
	MIGRATIONS = list
	ProfileSchema.CURRENT_VERSION = currentVersion
	return previous, previousVersion
end

export type MigrateError = "newer_version" | "missing_migration" | "migration_failed" | "invalid"

function ProfileSchema.migrate(data: any): (any, MigrateError?)
	if type(data) ~= "table" or type(data.schemaVersion) ~= "number" then
		return nil, "invalid"
	end
	if data.schemaVersion > ProfileSchema.CURRENT_VERSION then
		-- Dado salvo por um servidor com código mais novo: não carregar aqui,
		-- senão campos desconhecidos seriam perdidos no próximo salvamento.
		return nil, "newer_version"
	end
	while data.schemaVersion < ProfileSchema.CURRENT_VERSION do
		local step = MIGRATIONS[data.schemaVersion]
		if not step then
			return nil, "missing_migration"
		end
		local from = data.schemaVersion
		local ok, result = pcall(step, data)
		if not ok or type(result) ~= "table" then
			return nil, "migration_failed"
		end
		data = result
		data.schemaVersion = from + 1
	end
	return data, nil
end

local function isMoney(v: any): boolean
	return type(v) == "number"
		and v == v -- não é NaN
		and v >= 0
		and v <= ProfileSchema.MAX_BALANCE
		and math.floor(v) == v
end

-- Confere se o perfil está íntegro antes de salvar. Um perfil inválido nunca
-- é gravado: o último estado bom continua no DataStore.
function ProfileSchema.validate(p: any): (boolean, string?)
	if type(p) ~= "table" then
		return false, "profile is not a table"
	end
	if p.schemaVersion ~= ProfileSchema.CURRENT_VERSION then
		return false, "wrong schemaVersion"
	end
	local personal = p.personal
	if type(personal) ~= "table" then
		return false, "personal missing"
	end
	for _, field in { "cash", "diamonds", "lifetimeEarned", "lifetimeSpent" } do
		if not isMoney(personal[field]) then
			return false, `personal.{field} invalid`
		end
	end
	if type(p.businesses) ~= "table" then
		return false, "businesses missing"
	end
	for id, b in p.businesses do
		if type(id) ~= "string" or type(b) ~= "table" then
			return false, "business entry invalid"
		end
		for _, field in { "cash", "revenue", "expenses" } do
			if not isMoney(b[field]) then
				return false, `businesses.{id}.{field} invalid`
			end
		end
	end
	if
		type(p.ledger) ~= "table"
		or type(p.ledger.recentTxIds) ~= "table"
		or type(p.ledger.log) ~= "table"
	then
		return false, "ledger missing"
	end
	if type(p.receipts) ~= "table" or type(p.receipts.pending) ~= "table" then
		return false, "receipts missing"
	end
	if type(p.progression) ~= "table" or type(p.progression.level) ~= "number" then
		return false, "progression missing"
	end
	if type(p.tutorial) ~= "table" or type(p.tutorial.step) ~= "string" then
		return false, "tutorial missing"
	end
	if type(p.deeds) ~= "table" then
		return false, "deeds missing"
	end
	return true, nil
end

function ProfileSchema.deepCopy<T>(value: T): T
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in value :: any do
		copy[k] = ProfileSchema.deepCopy(v)
	end
	return (copy :: any) :: T
end

return ProfileSchema
