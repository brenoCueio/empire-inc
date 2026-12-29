--!strict
--[[
	DevToolsService: comandos de teste para validar os sistemas no Studio e no
	ambiente de TESTE. Fica totalmente DESLIGADO em produção.

	Quem pode usar:
	- No Studio: qualquer jogador do teste local.
	- No ambiente de teste: só UserIds em Shared.Config.Admins.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Admins = require(ReplicatedStorage.Shared.Config.Admins)
local Environment = require(ReplicatedStorage.Shared.Config.Environment)
local Validate = require(ReplicatedStorage.Shared.Logic.Validate)
local DemoStore = require(ReplicatedStorage.Shared.Config.DemoStore)
local CornerShop = require(ReplicatedStorage.Shared.Config.CornerShop)
local BuildService = require(script.Parent.BuildService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local EstateService = require(script.Parent.EstateService)
local NetService = require(script.Parent.NetService)
local SecurityService = require(script.Parent.SecurityService)
local WorldService = require(script.Parent.WorldService)
local ShopService = require(script.Parent.ShopService)

local AdminCodes = require(script.Parent.Parent.Config.AdminCodes)
local ProfileSchema = require(script.Parent.Parent.Core.ProfileSchema)

local DevToolsService = {}

local COMMANDS = {
	addCash = true,
	dusk = true,
	saveNow = true,
	printProfile = true,
	unlockPremium = true,
	buildDemo = true,
	rushDeliveries = true,
	stockDemo = true,
	sandbox = true,
	sandboxExit = true,
}

local function isAllowed(player: Player): boolean
	if not Environment.devToolsAllowed(DataService.environment) then
		return false
	end
	return RunService:IsStudio() or Admins[player.UserId] == true
end

-- Modo de teste: perfil novo só em memória (nunca salvo), com o
-- supermercado demo e, nas parcelas vizinhas, oficina, cinema e academia
-- prontos. O progresso de verdade fica intacto e volta ao sair (ou ao
-- entrar de novo no jogo).
local SANDBOX_PARCELS = { "2,0", "2,1", "1,0", "3,0", "1,1", "3,1" }
local PARTS =
	{ "part_oil", "part_oil_filter", "part_brake_pads", "part_tire", "part_battery", "part_wiper" }

local function placeFirst(
	player: Player,
	id: string,
	r: number,
	x0: number,
	x1: number,
	z0: number,
	z1: number
): boolean
	for z = z0, z1 do
		for x = x0, x1 do
			if BuildService.devBuild(player, { { i = id, x = x, z = z, f = 0, r = r } }) == 1 then
				return true
			end
		end
	end
	return false
end

local function enterSandbox(player: Player)
	local real = DataService.getProfile(player)
	if not real or DataService.inSandbox(player) then
		return
	end
	local data = ProfileSchema.default(os.time())
	data.personal.cash = 2_000_000
	data.settings = ProfileSchema.deepCopy(real.settings)
	data.tutorial = { step = "done", skipped = true }
	(data.estate :: any).home = real.estate.home
	data.shop.level = 12
	data.shop.open = true
	DataService.setSandbox(player, data)
	EstateService.reload(player)
	EstateService.devGrant(player, SANDBOX_PARCELS, DemoStore.FLOORS)
	BuildService.devBuild(player, DemoStore.entries())
	-- Oficina (parcela 1,0): dois boxes e peças no depósito.
	placeFirst(player, "service_bay", 0, 21, 37, 2, 16)
	placeFirst(player, "service_bay", 0, 21, 37, 2, 16)
	for _, id in PARTS do
		data.shop.stock[id] = (data.shop.stock[id] or 0) + 6
	end
	-- Cena piloto da fila 17 (parcela 3,0): loja de esquina.
	BuildService.devBuild(player, CornerShop.entries())
	-- Cinema (parcela 3,1): sala com carpete, tela centrada no fundo virada
	-- para a plateia e 3 fileiras uma atrás da outra (QA 0ac: antes saíam
	-- numa linha só, com a tela de lado).
	local room = {}
	for x = 66, 73 do
		for z = 28, 38 do
			table.insert(room, { i = "floor_carpet", x = x, z = z, f = 0, r = 0 })
		end
	end
	table.insert(room, { i = "cinema_screen", x = 68, z = 38, f = 0, r = 2 })
	for _, z in { 30, 32, 34 } do
		table.insert(room, { i = "cinema_seats", x = 68, z = z, f = 0, r = 0 })
	end
	BuildService.devBuild(player, room)
	-- Academia (parcela 1,1): armários e um de cada aparelho.
	placeFirst(player, "locker_bank", 0, 21, 37, 22, 36)
	for _, id in { "treadmill", "exercise_bike", "weight_bench" } do
		placeFirst(player, id, 0, 21, 37, 22, 36)
	end
	ShopService.devStock(player)
	NetService.get("Notify"):FireClient(player, "notify.dev.sandboxOn")
end

local function exitSandbox(player: Player)
	if not DataService.inSandbox(player) then
		return
	end
	DataService.setSandbox(player, nil)
	EstateService.reload(player)
	NetService.get("Notify"):FireClient(player, "notify.dev.sandboxOff")
end

function DevToolsService.init() end

function DevToolsService.start()
	if not Environment.devToolsAllowed(DataService.environment) then
		return -- produção: nem escuta o remote
	end
	-- Códigos de teste (texto conferido só aqui; o cliente só manda o que foi digitado).
	SecurityService.listen("RedeemCode", {
		capacity = 3,
		perSecond = 0.5,
		validate = function(text: any, ...)
			return select("#", ...) == 0 and type(text) == "string" and #text <= 40
		end,
	}, function(player: Player, text: string)
		local key = string.upper((string.gsub(text, "%s", "")))
		local code = AdminCodes[key]
		if not code or not code.users[player.UserId] then
			NetService.get("Notify"):FireClient(player, "notify.code.invalid")
			return
		end
		local ok = EconomyService.transact(player, {
			to = "personal",
			amount = code.amount,
			reason = "code.admin",
			category = "admin",
		})
		if ok then
			NetService.get("Notify"):FireClient(player, "notify.code.ok", { amount = code.amount })
		end
	end)

	SecurityService.listen("DevCommand", {
		capacity = 5,
		perSecond = 2,
		validate = function(command: any, amount: any, ...)
			if select("#", ...) > 0 or not Validate.oneOf(command, COMMANDS) then
				return false
			end
			if command == "addCash" then
				return Validate.integer(amount, 1, 1_000_000_000)
			end
			return amount == nil
		end,
	}, function(player: Player, command: string, amount: number?)
		if not isAllowed(player) then
			warn(`[DevTools] {player.UserId} sem permissão para {command}`)
			return
		end
		if command == "addCash" and amount then
			EconomyService.transact(player, {
				to = "personal",
				amount = amount,
				reason = "devtools.addCash",
				category = "admin",
			})
		elseif command == "unlockPremium" then
			-- Simula os Game Passes de expansão e de andares (só fora da produção).
			EstateService.devUnlockPremium(player)
		elseif command == "buildDemo" then
			-- Supermercado de demonstração (Config/DemoStore) para validar escala.
			EstateService.devGrant(player, DemoStore.PARCELS, DemoStore.FLOORS)
			BuildService.devBuild(player, DemoStore.entries())
		elseif command == "dusk" then
			-- Cena piloto: loja de esquina ao entardecer (luzes acesas). Só monta
			-- a loja no Modo de teste, para não mexer no terreno real.
			if DataService.inSandbox(player) then
				BuildService.devBuild(player, CornerShop.entries())
			end
			WorldService.setClock(18.2)
		elseif command == "stockDemo" then
			ShopService.devStock(player)
		elseif command == "rushDeliveries" then
			ShopService.devRush(player)
		elseif command == "sandbox" then
			enterSandbox(player)
		elseif command == "sandboxExit" then
			exitSandbox(player)
		elseif command == "saveNow" then
			print(`[DevTools] saveNow {player.UserId}: {DataService.saveNow(player.UserId)}`)
		elseif command == "printProfile" then
			local profile = DataService.getProfile(player)
			print(`[DevTools] perfil de {player.UserId}:`, profile)
		end
	end)
end

return DevToolsService
