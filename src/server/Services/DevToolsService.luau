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
local BuildService = require(script.Parent.BuildService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local EstateService = require(script.Parent.EstateService)
local NetService = require(script.Parent.NetService)
local SecurityService = require(script.Parent.SecurityService)
local WorldService = require(script.Parent.WorldService)
local ShopService = require(script.Parent.ShopService)

local AdminCodes = require(script.Parent.Parent.Config.AdminCodes)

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
}

local function isAllowed(player: Player): boolean
	if not Environment.devToolsAllowed(DataService.environment) then
		return false
	end
	return RunService:IsStudio() or Admins[player.UserId] == true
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
			-- Cena piloto: loja de esquina ao entardecer (luzes acesas).
			WorldService.setClock(18.2)
		elseif command == "stockDemo" then
			ShopService.devStock(player)
		elseif command == "rushDeliveries" then
			ShopService.devRush(player)
		elseif command == "saveNow" then
			print(`[DevTools] saveNow {player.UserId}: {DataService.saveNow(player.UserId)}`)
		elseif command == "printProfile" then
			local profile = DataService.getProfile(player)
			print(`[DevTools] perfil de {player.UserId}:`, profile)
		end
	end)
end

return DevToolsService
