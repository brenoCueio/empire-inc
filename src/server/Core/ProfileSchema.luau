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

-- No Roblox, pelo ReplicatedStorage; no Lune (testes), pelo caminho relativo.
local DriverLogic = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Logic.DriverLogic)
	else (require :: any)("../../shared/Logic/DriverLogic")
local VehiclesConfig = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Config.Vehicles)
	else (require :: any)("../../shared/Config/Vehicles")
local ShopLogic = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Logic.ShopLogic)
	else (require :: any)("../../shared/Logic/ShopLogic")
local StockLogic = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Logic.StockLogic)
	else (require :: any)("../../shared/Logic/StockLogic")
local SupplyBook = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Logic.SupplyBook)
	else (require :: any)("../../shared/Logic/SupplyBook")
local StaffLogic = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Logic.StaffLogic)
	else (require :: any)("../../shared/Logic/StaffLogic")
local DriveThruLogic = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Logic.DriveThruLogic)
	else (require :: any)("../../shared/Logic/DriveThruLogic")
local FuelLogic = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Logic.FuelLogic)
	else (require :: any)("../../shared/Logic/FuelLogic")
local ParkingFee = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Logic.ParkingFee)
	else (require :: any)("../../shared/Logic/ParkingFee")
local BakeryLogic = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Logic.BakeryLogic)
	else (require :: any)("../../shared/Logic/BakeryLogic")
local MachineLogic = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Logic.MachineLogic)
	else (require :: any)("../../shared/Logic/MachineLogic")
local UniformLogic = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Logic.UniformLogic)
	else (require :: any)("../../shared/Logic/UniformLogic")
local BankLogic = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Logic.BankLogic)
	else (require :: any)("../../shared/Logic/BankLogic")
local MallLogic = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Logic.MallLogic)
	else (require :: any)("../../shared/Logic/MallLogic")
local LoanLogic = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Logic.LoanLogic)
	else (require :: any)("../../shared/Logic/LoanLogic")
local FinanceLogic = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Logic.FinanceLogic)
	else (require :: any)("../../shared/Logic/FinanceLogic")
local CampaignLogic = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Logic.CampaignLogic)
	else (require :: any)("../../shared/Logic/CampaignLogic")
local BrandLogic = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Logic.BrandLogic)
	else (require :: any)("../../shared/Logic/BrandLogic")
local FleetLogic = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Logic.FleetLogic)
	else (require :: any)("../../shared/Logic/FleetLogic")
local Vehicles = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Config.Vehicles)
	else (require :: any)("../../shared/Config/Vehicles")
local ContractLogic = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Logic.ContractLogic)
	else (require :: any)("../../shared/Logic/ContractLogic")
local FolderLogic = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Logic.FolderLogic)
	else (require :: any)("../../shared/Logic/FolderLogic")
local GraphicsLogic = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Logic.GraphicsLogic)
	else (require :: any)("../../shared/Logic/GraphicsLogic")
local GemLogic = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Logic.GemLogic)
	else (require :: any)("../../shared/Logic/GemLogic")
local PremiumLogic = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Logic.PremiumLogic)
	else (require :: any)("../../shared/Logic/PremiumLogic")
local RewardLogic = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Logic.RewardLogic)
	else (require :: any)("../../shared/Logic/RewardLogic")
local HotelLogic = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Logic.HotelLogic)
	else (require :: any)("../../shared/Logic/HotelLogic")
local WorkshopLogic = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Logic.WorkshopLogic)
	else (require :: any)("../../shared/Logic/WorkshopLogic")
local DealerLogic = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Logic.DealerLogic)
	else (require :: any)("../../shared/Logic/DealerLogic")

local ProfileSchema = {}

ProfileSchema.CURRENT_VERSION = 11
ProfileSchema.MAX_BALANCE = 1_000_000_000_000 -- $1 trilhão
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
	-- Território do jogador (parcelas, andares e construções). Ver EstateLogic.
	estate: {
		parcels: { [string]: boolean },
		cashBought: number,
		floors: number,
		premiumFloors: boolean,
		passes: { [string]: boolean },
		layout: { [string]: any },
		seq: number,
		spots: number, -- vagas compradas para sempre (SpotLogic)
	},
	progression: { xp: number, level: number },
	settings: {
		locale: string?,
		favs: { [string]: boolean }?,
		folders: { { n: string, i: { [string]: boolean } } }?, -- FolderLogic
		sw: { { c: number, m: number? } }?,
	},
	gems: any?, -- GemLogic: histórico de diamantes
	store: any?, -- PremiumLogic: histórico da loja premium
	rewards: any?, -- RewardLogic: calendário, sequência e presentes
	supply: any?, -- SupplyBook: favoritos, listas e últimas compras
	brand: { n: string, c: number }?, -- nome filtrado pelo Roblox + cor
	ledger: {
		recentTxIds: { string },
		log: { AuditEntry },
	},
	-- Tutorial introdutório: id do passo atual (ver Shared.Config.Tutorial).
	tutorial: { step: string, skipped: boolean? },
	-- Loja (V0.3): depósito e lotes a caminho. Ver Shared.Logic.StockLogic.
	shop: {
		stock: { [string]: number },
		deliveries: { [string]: { p: string, b: number, due: number, cost: number } },
		lotSeq: number,
		-- V0.3 (v6): expositores, loja aberta, nota e estatísticas. Ver ShopLogic.
		shelves: { [string]: { p: string, u: number } },
		open: boolean,
		rating: { avg: number, n: number },
		stats: { sales: number, units: number, customers: number, lost: number },
		-- v7: preço por produto (ajuste em %) e nível da loja.
		prices: { [string]: number },
		xp: number,
		level: number,
		-- v9 (V0.3b): caixas na caçamba da picape e contador de compras no centro.
		cargo: { [string]: number },
		cargoSeq: number,
		-- Pedido de retirada maior que a caçamba (12.2): resto pago guardado.
		pickup: { id: string, p: string, n: number, got: number }?,
		-- v10: caixas na área de recebimento, caixa na mão e funcionários.
		dock: { [string]: number },
		hand: { p: string, u: number }?,
		staff: { [string]: number },
		crew: any?, -- StaffLogic: { [role]: { Member } }
		ovens: any?, -- BakeryLogic: { [pid] = { s, j } }
		baked: any?, -- BakeryLogic: { n, lost }
		machines: any?, -- MachineLogic: { seq, list = { [pid] = Machine } }
		uniforms: any?, -- UniformLogic: { [role]: { p, c, h } }
		staffSeq: number?,
		drivers: any?, -- DriverLogic: { [vehicleId] = { p, b, on } }
	},
	-- Objetivos opcionais (v8; `done` e `track` são opcionais). Ver MissionLogic.
	missions: { index: number, done: { [string]: boolean }?, track: string? },
	receipts: {
		-- Compras já entregues no perfil mas ainda não confirmadas no livro
		-- permanente de compras (PurchaseLedger). Ver ReceiptProcessor.
		pending: { [string]: number },
	},
}

-- Limites do território (iguais a Config.Estate; um teste confere). Ficam
-- aqui para este módulo não depender da pasta Shared.
ProfileSchema.ESTATE_PARCELS = 5
ProfileSchema.ESTATE_MAX_FLOORS = 10

-- Território inicial: só a parcela do meio da frente (2,0) e o térreo. Tem que
-- bater com EstateLogic.new(Config.Estate); um teste confere.
function ProfileSchema.defaultEstate(): any
	return {
		parcels = { ["2,0"] = true },
		cashBought = 0,
		floors = 1,
		premiumFloors = false,
		passes = {},
		layout = {},
		seq = 0,
		spots = 0,
	}
end

-- Empresa da V0.3: o minimercado, com caixa próprio (igual a Config.Products).
ProfileSchema.STARTER_BUSINESS_ID = "minimarket"

function ProfileSchema.defaultBusiness(): BusinessAccount
	return {
		cash = 0,
		revenue = 0,
		expenses = 0,
		kind = "Minimarket",
		deedId = nil,
		ownerUserId = 0,
		partners = {},
	}
end

function ProfileSchema.defaultShop(): any
	return {
		stock = {},
		deliveries = {},
		lotSeq = 0,
		shelves = {},
		open = false,
		rating = { avg = 0, n = 0 },
		stats = { sales = 0, units = 0, customers = 0, lost = 0 },
		prices = {},
		xp = 0,
		level = 1,
		cargo = {},
		cargoSeq = 0,
		dock = {},
		hand = nil,
		staff = { cashier = 0, stocker = 0, restocker = 0 },
	}
end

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
		businesses = { [ProfileSchema.STARTER_BUSINESS_ID] = ProfileSchema.defaultBusiness() },
		estate = ProfileSchema.defaultEstate(),
		progression = { xp = 0, level = 1 },
		settings = {},
		ledger = { recentTxIds = {}, log = {} },
		tutorial = { step = "claimLot" },
		shop = ProfileSchema.defaultShop(),
		missions = { index = 1 },
		receipts = { pending = {} },
	}
end

-- Preços da V0.2 (congelados aqui: a migração v3 -> v4 devolve o que foi gasto
-- mesmo se o catálogo mudar depois).
local V3_PARCEL_PRICES = { 7_500, 12_000, 20_000, 32_000, 50_000, 75_000, 110_000, 160_000 }
local V3_ITEM_PRICES: { [string]: number } = {
	floor_concrete = 15,
	floor_wood = 30,
	floor_tile = 40,
	floor_slab = 220,
	floor_wood_big = 440,
	wall = 60,
	wall_window = 110,
	wall_door = 140,
	half_wall = 35,
	stairs = 400,
	elevator = 2_500,
	counter = 350,
	shelf = 220,
	fridge = 480,
	table = 140,
	chair = 45,
	plant = 60,
	lamp = 90,
	bench = 95,
	planter = 120,
}

-- Quanto um território da V0.2 custou em $ (parcelas + itens), para devolver.
function ProfileSchema.v3EstateRefund(estate: any): number
	if type(estate) ~= "table" then
		return 0
	end
	local total = 0
	local bought = if type(estate.cashBought) == "number" then estate.cashBought else 0
	for n = 1, math.min(bought, #V3_PARCEL_PRICES) do
		total += V3_PARCEL_PRICES[n]
	end
	if type(estate.layout) == "table" then
		for _, entry in estate.layout do
			local price = type(entry) == "table" and V3_ITEM_PRICES[entry.i]
			if type(price) == "number" then
				total += price
			end
		end
	end
	return total
end

-- v10 -> v11: a vaga vira direito permanente. Quem já tinha vagas no terreno
-- fica com esse número de desbloqueios sem pagar nada, e elas seguem valendo
-- onde estão mesmo sem piso de asfalto embaixo (marca `o`).
function ProfileSchema.migrateParking(p: any): any
	local count = 0
	for _, e in p.estate.layout do
		if e.i == "parking_spot" then
			count += 1
			if (e.f or 0) == 0 then
				e.o = true
			end
		end
	end
	p.estate.spots = count
	return p
end

-- MIGRATIONS[n] recebe um perfil na versão n e devolve na versão n + 1.
local MIGRATIONS: { [number]: (any) -> any } = {
	-- v1 -> v2 (V0.1): tutorial introdutório.
	[1] = function(p)
		local hasDeed = type(p.deeds) == "table" and next(p.deeds) ~= nil
		p.tutorial = { step = if hasDeed then "welcome" else "claimLot" }
		return p
	end,
	-- v2 -> v3 (V0.2): terrenos pequenos viram território com parcelas. As
	-- escrituras da V0.1 não tinham construções, então nada se perde.
	[2] = function(p)
		p.estate = ProfileSchema.defaultEstate()
		p.deeds = nil
		local step = type(p.tutorial) == "table" and p.tutorial.step or nil
		if step ~= "done" then
			p.tutorial = { step = "welcome" }
		end
		return p
	end,
	-- v3 -> v4 (revisão da V0.2): o território passa a ter frente para a rua
	-- (parcela inicial na frente) e coordenadas locais. A planta antiga não
	-- tem como ser reposicionada com sentido, então o território recomeça e
	-- TUDO o que foi gasto nele em $ volta para a carteira. Andares comprados
	-- continuam; passes premium são entregues de novo ao entrar (passes = {}).
	[3] = function(p)
		local old = p.estate
		local refund = ProfileSchema.v3EstateRefund(old)
		local fresh = ProfileSchema.defaultEstate()
		if type(old) == "table" then
			if type(old.floors) == "number" then
				fresh.floors = old.floors
			end
			fresh.premiumFloors = old.premiumFloors == true
			if type(old.seq) == "number" then
				fresh.seq = old.seq -- ids de itens nunca se repetem
			end
		end
		p.estate = fresh
		if type(p.personal) == "table" and type(p.personal.cash) == "number" then
			p.personal.cash = math.min(p.personal.cash + refund, ProfileSchema.MAX_BALANCE)
		end
		return p
	end,
	-- v4 -> v5 (V0.3a): loja com depósito e lotes; caixa do minimercado. Só
	-- acrescenta campos: nada some.
	[4] = function(p)
		if type(p.businesses) ~= "table" then
			p.businesses = {}
		end
		if type(p.businesses[ProfileSchema.STARTER_BUSINESS_ID]) ~= "table" then
			p.businesses[ProfileSchema.STARTER_BUSINESS_ID] = ProfileSchema.defaultBusiness()
		end
		if type(p.shop) ~= "table" then
			p.shop = { stock = {}, deliveries = {}, lotSeq = 0 }
		end
		return p
	end,
	-- v5 -> v6 (V0.3): prateleiras, loja aberta, nota e estatísticas.
	[5] = function(p)
		local shop = p.shop
		shop.shelves = if type(shop.shelves) == "table" then shop.shelves else {}
		shop.open = false
		shop.rating = { avg = 0, n = 0 }
		shop.stats = { sales = 0, units = 0, customers = 0, lost = 0 }
		return p
	end,
	-- v6 -> v7 (V0.3): preços por produto e nível da loja.
	[6] = function(p)
		p.shop.prices = {}
		p.shop.xp = 0
		p.shop.level = 1
		return p
	end,
	-- v7 -> v8 (V0.3): missões de introdução.
	[7] = function(p)
		p.missions = { index = 1 }
		return p
	end,
	-- v8 -> v9 (V0.3b): carga da picape.
	[8] = function(p)
		p.shop.cargo = {}
		p.shop.cargoSeq = 0
		return p
	end,
	-- v9 -> v10: saldo único (o caixa das empresas volta para o jogador; os
	-- relatórios de faturamento/despesas continuam), caixas físicas e equipe.
	[9] = function(p)
		for _, b in p.businesses do
			if type(b.cash) == "number" and b.cash > 0 then
				p.personal.cash += b.cash
				b.cash = 0
			end
		end
		p.shop.dock = {}
		p.shop.staff = { cashier = 0, stocker = 0, restocker = 0 }
		return p
	end,
	[10] = ProfileSchema.migrateParking,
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
	local gfx = type(p.settings) == "table" and p.settings.gfx
	if gfx and not GraphicsLogic.isValid(gfx) then
		return false, "settings.gfx"
	end
	local folders = type(p.settings) == "table" and p.settings.folders
	if folders and not FolderLogic.isValid(folders) then
		return false, "settings.folders"
	end
	-- Cores salvas do pincel (fila 14): até 8, índices inteiros da paleta.
	local sw = type(p.settings) == "table" and p.settings.sw
	if sw ~= nil and sw ~= false then
		if type(sw) ~= "table" or #sw > 8 then
			return false, "settings.sw"
		end
		for _, e in sw do
			if
				type(e) ~= "table"
				or type(e.c) ~= "number"
				or e.c < 1
				or math.floor(e.c) ~= e.c
				or (e.m ~= nil and (type(e.m) ~= "number" or e.m < 1 or math.floor(e.m) ~= e.m))
			then
				return false, "settings.sw"
			end
		end
	end
	if p.brand ~= nil and not BrandLogic.isValid(p.brand) then
		return false, "brand"
	end
	if p.finance ~= nil and not FinanceLogic.isValid(p.finance) then
		return false, "finance"
	end
	if p.loan ~= nil and not LoanLogic.isValid(p.loan) then
		return false, "loan"
	end
	-- Calendário, sequência e presentes (V50, P1; criado no primeiro acesso).
	if p.rewards ~= nil and not RewardLogic.isValid(p.rewards) then
		return false, "rewards"
	end
	if p.gems ~= nil and not GemLogic.isValid(p.gems) then
		return false, "gems"
	end
	if p.store ~= nil and not PremiumLogic.isValid(p.store) then
		return false, "store"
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
	local shop = p.shop
	if type(shop) ~= "table" or type(shop.stock) ~= "table" or type(shop.deliveries) ~= "table" then
		return false, "shop missing"
	end
	if
		type(shop.lotSeq) ~= "number"
		or shop.lotSeq < 0
		or math.floor(shop.lotSeq) ~= shop.lotSeq
	then
		return false, "shop.lotSeq"
	end
	for k, v in shop.stock do
		if type(k) ~= "string" or type(v) ~= "number" or v < 0 or math.floor(v) ~= v then
			return false, "shop.stock"
		end
	end
	for k, d in shop.deliveries do
		if
			type(k) ~= "string"
			or type(d) ~= "table"
			or type(d.p) ~= "string"
			or type(d.b) ~= "number"
			or d.b < 1
			or type(d.due) ~= "number"
			or type(d.cost) ~= "number"
		then
			return false, "shop.deliveries"
		end
	end
	if type(shop.shelves) ~= "table" or type(shop.open) ~= "boolean" then
		return false, "shop.shelves"
	end
	for k, v in shop.shelves do
		if
			type(k) ~= "string"
			or type(v) ~= "table"
			or type(v.p) ~= "string"
			or type(v.u) ~= "number"
			or v.u < 0
			or math.floor(v.u) ~= v.u
			or (v.t ~= nil and type(v.t) ~= "number")
		then
			return false, "shop.shelves entry"
		end
	end
	if
		type(shop.rating) ~= "table"
		or type(shop.rating.avg) ~= "number"
		or type(shop.rating.n) ~= "number"
	then
		return false, "shop.rating"
	end
	if type(shop.stats) ~= "table" then
		return false, "shop.stats"
	end
	for _, field in { "sales", "units", "customers", "lost" } do
		local v = shop.stats[field]
		if type(v) ~= "number" or v < 0 or math.floor(v) ~= v then
			return false, `shop.stats.{field}`
		end
	end
	if
		type(p.missions) ~= "table"
		or type(p.missions.index) ~= "number"
		or p.missions.index < 1
		or math.floor(p.missions.index) ~= p.missions.index
		or (p.missions.done ~= nil and type(p.missions.done) ~= "table")
		or (p.missions.track ~= nil and type(p.missions.track) ~= "string")
	then
		return false, "missions"
	end
	if type(shop.cargo) ~= "table" or type(shop.cargoSeq) ~= "number" or shop.cargoSeq < 0 then
		return false, "shop.cargo"
	end
	for k, v in shop.cargo do
		if type(k) ~= "string" or type(v) ~= "number" or v < 1 or math.floor(v) ~= v then
			return false, "shop.cargo entry"
		end
	end
	if type(shop.dock) ~= "table" or type(shop.staff) ~= "table" then
		return false, "shop.dock"
	end
	if shop.partial ~= nil then
		if type(shop.partial) ~= "table" then
			return false, "shop.partial"
		end
		for k, v in shop.partial do
			if type(k) ~= "string" or type(v) ~= "number" or v < 1 or math.floor(v) ~= v then
				return false, "shop.partial entry"
			end
		end
	end
	if shop.assign ~= nil then
		if type(shop.assign) ~= "table" then
			return false, "shop.assign"
		end
		for k, v in shop.assign do
			if type(k) ~= "string" or type(v) ~= "string" then
				return false, "shop.assign entry"
			end
		end
	end
	for k, v in shop.dock do
		if type(k) ~= "string" or type(v) ~= "number" or v < 1 or math.floor(v) ~= v then
			return false, "shop.dock entry"
		end
	end
	for k, v in shop.staff do
		if type(k) ~= "string" or type(v) ~= "number" or v < 0 or math.floor(v) ~= v then
			return false, "shop.staff entry"
		end
	end
	-- Equipe nomeada (13.1, opcional; criada sob demanda a partir da contagem).
	if not StaffLogic.isValidCrew(shop.crew) then
		return false, "shop.crew"
	end
	if not MachineLogic.isValid(shop.machines) then
		return false, "shop.machines"
	end
	if not UniformLogic.isValid(shop.uniforms) then
		return false, "shop.uniforms"
	end
	if not DriverLogic.isValid(shop.drivers, VehiclesConfig) then
		return false, "shop.drivers"
	end
	-- Banco fictício (opcional): custódia sempre fechada com as obrigações.
	if shop.bank ~= nil and not BankLogic.isValid(shop.bank) then
		return false, "shop.bank"
	end
	if shop.mall ~= nil and not MallLogic.isValid(shop.mall) then
		return false, "shop.mall"
	end
	if shop.dealer ~= nil and not DealerLogic.isValid(shop.dealer) then
		return false, "shop.dealer"
	end
	if shop.workshop ~= nil and not WorkshopLogic.isValid(shop.workshop) then
		return false, "shop.workshop"
	end
	if shop.hotel ~= nil and not HotelLogic.isValid(shop.hotel) then
		return false, "shop.hotel"
	end
	if not DriveThruLogic.isValid(shop.drive) then
		return false, "shop.drive"
	end
	if not FuelLogic.isValid(shop.fuel) then
		return false, "shop.fuel"
	end
	if not ParkingFee.isValid(shop.parking) then
		return false, "shop.parking"
	end
	if shop.contracts ~= nil and not ContractLogic.isValid(shop.contracts) then
		return false, "shop.contracts"
	end
	if shop.contractSeq ~= nil and (type(shop.contractSeq) ~= "number" or shop.contractSeq < 0) then
		return false, "shop.contractSeq"
	end
	if shop.campaigns ~= nil and not CampaignLogic.isValid(shop.campaigns) then
		return false, "shop.campaigns"
	end
	if shop.campaignSeq ~= nil and (type(shop.campaignSeq) ~= "number" or shop.campaignSeq < 0) then
		return false, "shop.campaignSeq"
	end
	if not ShopLogic.isMenuValid(shop.menuOff) then
		return false, "shop.menuOff"
	end
	if not StockLogic.isPickupValid(shop.pickup) then
		return false, "shop.pickup"
	end
	-- Compra por unidade (opcional): caixas incompletas e pedidos do carrinho.
	if not StockLogic.isOpenValid(shop.dockOpen) or not StockLogic.isOpenValid(shop.cargoOpen) then
		return false, "shop.open boxes"
	end
	for _, d in shop.deliveries do
		if not StockLogic.isLotExtraValid(d) then
			return false, "shop.deliveries units"
		end
	end
	if not StockLogic.isOrdersValid(shop.orders) then
		return false, "shop.orders"
	end
	if not SupplyBook.isValid(p.supply) then
		return false, "supply"
	end
	if shop.fleet ~= nil and not FleetLogic.isValid(shop.fleet, Vehicles) then
		return false, "shop.fleet"
	end
	-- Padaria (opcional): fornos, fornadas e contagem do que foi assado.
	if not BakeryLogic.isValid(shop.ovens, shop.baked) then
		return false, "shop.ovens"
	end
	-- Estações de receita (opcional): pid -> ingrediente -> quantidade (ml/g/un.).
	if shop.station ~= nil then
		if type(shop.station) ~= "table" then
			return false, "shop.station"
		end
		for pid, stock in shop.station do
			if type(pid) ~= "string" or type(stock) ~= "table" then
				return false, "shop.station entry"
			end
			for k, q in stock do
				if type(k) ~= "string" or type(q) ~= "number" or q ~= q or q < 0 or q > 1e6 then
					return false, "shop.station stock"
				end
			end
		end
	end
	if
		shop.hand ~= nil
		and (
			type(shop.hand) ~= "table"
			or type(shop.hand.p) ~= "string"
			or type(shop.hand.u) ~= "number"
		)
	then
		return false, "shop.hand"
	end
	if type(shop.prices) ~= "table" then
		return false, "shop.prices"
	end
	for k, v in shop.prices do
		if
			type(k) ~= "string"
			or type(v) ~= "number"
			or v < -100
			or v > 100
			or math.floor(v) ~= v
		then
			return false, "shop.prices entry"
		end
	end
	for _, field in { "xp", "level" } do
		local v = shop[field]
		if type(v) ~= "number" or v < 0 or math.floor(v) ~= v then
			return false, `shop.{field}`
		end
	end
	if type(p.progression) ~= "table" or type(p.progression.level) ~= "number" then
		return false, "progression missing"
	end
	if type(p.tutorial) ~= "table" or type(p.tutorial.step) ~= "string" then
		return false, "tutorial missing"
	end
	local e = p.estate
	if type(e) ~= "table" or type(e.parcels) ~= "table" or type(e.passes) ~= "table" then
		return false, "estate missing"
	end
	for k, v in e.parcels do
		local px, pz
		if type(k) == "string" then
			px, pz = string.match(k, "^(%d+),(%d+)$")
		end
		local n = ProfileSchema.ESTATE_PARCELS
		if v ~= true or not px or tonumber(px) >= n or tonumber(pz) >= n then
			return false, "estate.parcels entry"
		end
	end
	local function isCount(v: any): boolean
		return type(v) == "number" and v == v and v >= 0 and math.floor(v) == v
	end
	if
		not isCount(e.cashBought)
		or not isCount(e.seq)
		or not isCount(e.spots)
		or not isCount(e.floors)
		or e.floors < 1
		or e.floors > ProfileSchema.ESTATE_MAX_FLOORS
	then
		return false, "estate counters"
	end
	if type(e.premiumFloors) ~= "boolean" or type(e.layout) ~= "table" then
		return false, "estate.layout"
	end
	for pid, item in e.layout do
		if
			type(pid) ~= "string"
			or type(item) ~= "table"
			or type(item.i) ~= "string"
			or not isCount(item.x)
			or not isCount(item.z)
			or not isCount(item.r)
			or (item.f ~= nil and not isCount(item.f))
			or type(item.t) ~= "number"
			or (item.o ~= nil and item.o ~= true)
		then
			return false, `estate.layout.{pid}`
		end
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
